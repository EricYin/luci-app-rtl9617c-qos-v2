// SPDX-License-Identifier: GPL-2.0-or-later
#include <linux/ctype.h>
#include <linux/jhash.h>
#include <linux/string.h>
#include <linux/unaligned.h>
#include <linux/in.h>
#include <linux/in6.h>
#include "rtl9617c-dpi.h"

u32 dpi_domain_hash(const char *s, size_t len)
{
	return jhash(s, (u32)len, 0x9617c200U);
}

static bool ipv4_prefix_match(__be32 addr, __be32 net, u8 prefix_len)
{
	u32 mask;

	if (prefix_len == 0)
		return true;
	if (prefix_len >= 32)
		return addr == net;
	mask = ~((1U << (32 - prefix_len)) - 1U);
	return (ntohl(addr) & mask) == (ntohl(net) & mask);
}

static bool ipv6_prefix_match(const struct in6_addr *a,
			      const struct in6_addr *b, u8 prefix_len)
{
	u8 full = prefix_len / 8;
	u8 rem = prefix_len % 8;

	if (prefix_len == 0)
		return true;
	if (prefix_len > 128)
		prefix_len = 128;
	if (full && memcmp(a->s6_addr, b->s6_addr, full) != 0)
		return false;
	if (rem) {
		u8 mask = (u8)(0xffU << (8 - rem));

		if ((a->s6_addr[full] & mask) != (b->s6_addr[full] & mask))
			return false;
	}
	return true;
}

bool dpi_is_exempt_rcu(const struct dpi_ruleset *rs,
		       const struct dpi_tuple_key *key)
{
	u32 i;

	if (!rs || !rs->n_exempts)
		return false;

	for (i = 0; i < rs->n_exempts; i++) {
		const struct dpi_exempt_rule *ex = &rs->exempts[i];

		if (ex->family != key->family)
			continue;
		if (key->family == AF_INET) {
			if (ipv4_prefix_match(key->ip.v4.src, ex->addr.v4, ex->prefix_len) ||
			    ipv4_prefix_match(key->ip.v4.dst, ex->addr.v4, ex->prefix_len))
				return true;
		} else if (key->family == AF_INET6) {
			if (ipv6_prefix_match(&key->ip.v6.src, &ex->addr.v6, ex->prefix_len) ||
			    ipv6_prefix_match(&key->ip.v6.dst, &ex->addr.v6, ex->prefix_len))
				return true;
		}
	}
	return false;
}

static const struct dpi_dom_rule *dpi_lookup_domain_exact(const struct dpi_ruleset *rs,
							  const char *host, size_t len)
{
	u32 h = dpi_domain_hash(host, len);
	u32 bkt = h & (DPI_DOM_HASH_BUCKETS - 1);
	const struct dpi_dom_rule *r;

	hlist_for_each_entry(r, &rs->dom_ht[bkt], hnode) {
		if (r->hash == h && r->dom_len == len &&
		    memcmp(r->domain, host, len) == 0)
			return r;
	}
	return NULL;
}

/* Match exact host and parent suffixes (e.g. a.b.douyinvod.com -> douyinvod.com). */
static const struct dpi_dom_rule *dpi_lookup_domain_suffix(const struct dpi_ruleset *rs,
							   const char *host, size_t len)
{
	const char *p = host;
	size_t rem = len;
	int depth = 0;

	if (!rs || !rs->n_doms || len < 3 || len >= DPI_HOST_LEN)
		return NULL;

	while (rem >= 3 && depth < 8) {
		const struct dpi_dom_rule *r = dpi_lookup_domain_exact(rs, p, rem);
		const char *dot;

		if (r)
			return r;
		dot = memchr(p, '.', rem);
		if (!dot)
			break;
		rem -= (size_t)(dot - p) + 1;
		p = dot + 1;
		depth++;
	}
	return NULL;
}

/* Copy and lowercase hostname, rejecting non-DNS characters. */
static size_t dpi_copy_clean_host(char *dst, size_t dst_cap,
				  const u8 *src, size_t src_len)
{
	size_t i, out = 0;

	if (src_len == 0 || src_len >= dst_cap)
		return 0;

	for (i = 0; i < src_len; i++) {
		u8 c = src[i];

		if (c == ':' || c == '\r' || c == '\n' || c == ' ' || c == '\t')
			break;
		if (c >= 'A' && c <= 'Z')
			c = (u8)(c + ('a' - 'A'));
		if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ||
		      c == '.' || c == '-' || c == '_'))
			return 0;
		dst[out++] = (char)c;
	}
	while (out > 0 && dst[out - 1] == '.')
		out--;
	if (out < 3 || !memchr(dst, '.', out))
		return 0;
	dst[out] = '\0';
	return out;
}

/* Parse TLS ClientHello SNI extension with strict bounds verification. */
static size_t dpi_extract_tls_sni(const u8 *data, size_t len,
				  char *out, size_t out_cap)
{
	size_t pos;
	u16 rec_len, cs_len, ext_total, ext_end;
	u8 sid_len, comp_len;

	/* 5-byte TLS record header + 4-byte Handshake header + 2B ver + 32B random */
	if (len < 44)
		return 0;
	if (data[0] != 0x16 || data[1] != 0x03 || data[2] > 0x04)
		return 0;
	rec_len = get_unaligned_be16(data + 3);
	if (rec_len < 39)
		return 0;
	if (data[5] != 0x01) /* HandshakeType: ClientHello */
		return 0;

	pos = 5 + 4 + 2 + 32; /* 43: session_id_len */
	if (pos >= len)
		return 0;
	sid_len = data[pos++];
	if (pos + sid_len + 2 > len)
		return 0;
	pos += sid_len;

	cs_len = get_unaligned_be16(data + pos);
	pos += 2;
	if (pos + cs_len + 1 > len)
		return 0;
	pos += cs_len;

	comp_len = data[pos++];
	if (pos + comp_len + 2 > len)
		return 0;
	pos += comp_len;

	ext_total = get_unaligned_be16(data + pos);
	pos += 2;
	ext_end = (u16)min_t(size_t, len, pos + ext_total);

	while (pos + 4 <= ext_end) {
		u16 etype = get_unaligned_be16(data + pos);
		u16 elen = get_unaligned_be16(data + pos + 2);

		pos += 4;
		if (pos + elen > ext_end)
			break;

		if (etype == 0x0000 && elen >= 5) {
			u16 list_len = get_unaligned_be16(data + pos);
			u8 name_type = data[pos + 2];
			u16 name_len = get_unaligned_be16(data + pos + 3);

			if (name_type == 0x00 && list_len >= name_len + 3 &&
			    5U + name_len <= elen)
				return dpi_copy_clean_host(out, out_cap,
							   data + pos + 5, name_len);
			return 0;
		}
		pos += elen;
	}
	return 0;
}

static bool dpi_is_http_method(const u8 *d, size_t len)
{
	if (len < 16)
		return false;
	return (memcmp(d, "GET ", 4) == 0 ||
		memcmp(d, "POST ", 5) == 0 ||
		memcmp(d, "HEAD ", 5) == 0 ||
		memcmp(d, "PUT ", 4) == 0 ||
		memcmp(d, "DELETE ", 7) == 0 ||
		memcmp(d, "OPTIONS ", 8) == 0 ||
		memcmp(d, "CONNECT ", 8) == 0);
}

static size_t dpi_extract_http_host(const u8 *data, size_t len,
				    char *out, size_t out_cap)
{
	size_t pos = 0;

	if (!dpi_is_http_method(data, len))
		return 0;

	while (pos + 7 < len) {
		const u8 *nl = memchr(data + pos, '\n', len - pos);
		size_t line_start, line_end;

		if (!nl)
			break;
		line_start = (size_t)(nl - data) + 1;
		if (line_start + 6 >= len)
			break;
		if (data[line_start] == '\r' || data[line_start] == '\n')
			break;

		if (strncasecmp((const char *)(data + line_start), "host:", 5) == 0) {
			size_t v = line_start + 5;

			while (v < len && (data[v] == ' ' || data[v] == '\t'))
				v++;
			line_end = v;
			while (line_end < len && data[line_end] != '\r' &&
			       data[line_end] != '\n')
				line_end++;
			return dpi_copy_clean_host(out, out_cap,
						   data + v, line_end - v);
		}
		pos = line_start;
	}
	return 0;
}

/* Strict BitTorrent / DHT / uTP / Tracker detector to avoid gaming false positives. */
static bool dpi_detect_bt(u8 proto, u16 sport, u16 dport,
			  const u8 *d, size_t len)
{
	if (proto == IPPROTO_TCP) {
		/* Standard BitTorrent TCP handshake */
		if (len >= 20 && d[0] == 19 &&
		    memcmp(d + 1, "BitTorrent protocol", 19) == 0)
			return true;
		/* HTTP tracker announce */
		if (len >= 28 && memcmp(d, "GET ", 4) == 0 &&
		    (strnstr((const char *)d, "info_hash=", len) != NULL &&
		     strnstr((const char *)d, "peer_id=", len) != NULL))
			return true;
		return false;
	}

	if (proto == IPPROTO_UDP) {
		/* Ignore well-known DNS / NTP / QUIC ports */
		if (dport == 53 || sport == 53 || dport == 123 || sport == 123 ||
		    dport == 443 || sport == 443)
			return false;

		/* BitTorrent Mainline DHT (Bencode dictionary) */
		if (len >= 18 && d[0] == 'd' && d[1] == '1' && d[2] == ':' &&
		    (d[3] == 'a' || d[3] == 'r' || d[3] == 'q' || d[3] == 'e') &&
		    (strnstr((const char *)d, "2:id20:", len) != NULL ||
		     strnstr((const char *)d, "9:info_hash", len) != NULL ||
		     strnstr((const char *)d, "4:ping", len) != NULL ||
		     strnstr((const char *)d, "9:find_node", len) != NULL ||
		     strnstr((const char *)d, "9:get_peers", len) != NULL ||
		     strnstr((const char *)d, "13:announce_peer", len) != NULL))
			return true;

		/* UDP Tracker Connect (BEP-15): 64-bit magic 0x41727101980, action=0 */
		if (len == 16 &&
		    get_unaligned_be64(d) == 0x0000041727101980ULL &&
		    get_unaligned_be32(d + 8) == 0)
			return true;

		/* uTP (BEP-29) ST_SYN packet: type=4, ver=1 (0x41), ext<=2, ack_nr==0 */
		if (len >= 20 && len <= 40 && sport > 1024 && dport > 1024 &&
		    d[0] == 0x41 && d[1] <= 2 &&
		    get_unaligned_be16(d + 18) == 0 &&
		    get_unaligned_be16(d + 16) <= 2) {
			u32 wnd = get_unaligned_be32(d + 12);

			if (wnd >= 16384 && wnd <= 4194304)
				return true;
		}
	}
	return false;
}

static const void *dpi_memmem(const u8 *hay, size_t hlen,
			      const u8 *needle, size_t nlen)
{
	size_t i;

	if (nlen == 0 || nlen > hlen)
		return NULL;
	for (i = 0; i <= hlen - nlen; i++) {
		if (hay[i] == needle[0] && memcmp(hay + i, needle, nlen) == 0)
			return hay + i;
	}
	return NULL;
}

void dpi_inspect_payload(const struct dpi_ruleset *rs,
			 u8 proto, u16 sport, u16 dport,
			 const u8 *payload, size_t len,
			 bool anti_bt, u8 bt_cos,
			 struct dpi_match_result *res)
{
	size_t hlen = 0;
	u32 i;

	memset(res, 0, sizeof(*res));
	if (!payload || len == 0)
		return;

	/* 1. Strict BitTorrent / DHT / uTP / Tracker detection */
	if (anti_bt && dpi_detect_bt(proto, sport, dport, payload, len)) {
		res->matched = true;
		res->is_bt = true;
		res->cos = bt_cos & 0x7;
		res->source = DPI_SRC_BT_DPI;
		return;
	}

	/* 2. TLS ClientHello SNI & HTTP Host extraction + domain suffix lookup */
	if (proto == IPPROTO_TCP) {
		hlen = dpi_extract_tls_sni(payload, len, res->host, sizeof(res->host));
		if (hlen > 0) {
			const struct dpi_dom_rule *dr = dpi_lookup_domain_suffix(rs, res->host, hlen);

			if (dr) {
				res->matched = true;
				res->cos = dr->cos & 0x7;
				res->source = DPI_SRC_TLS_SNI;
				res->app_slot = dr->app_slot;
				return;
			}
		} else {
			hlen = dpi_extract_http_host(payload, len, res->host, sizeof(res->host));
			if (hlen > 0) {
				const struct dpi_dom_rule *dr = dpi_lookup_domain_suffix(rs, res->host, hlen);

				if (dr) {
					res->matched = true;
					res->cos = dr->cos & 0x7;
					res->source = DPI_SRC_HTTP_HOST;
					res->app_slot = dr->app_slot;
					return;
				}
			}
		}
	}

	/* 3. Native OpenAppFilter byte-offset + literal + port rules */
	if (!rs || !rs->n_sigs)
		return;

	for (i = 0; i < rs->n_sigs; i++) {
		const struct dpi_sig_rule *sr = &rs->sigs[i];
		u8 j;

		if (sr->proto && sr->proto != proto)
			continue;
		if (sr->port_min || sr->port_max) {
			bool dp_ok = (dport >= sr->port_min && dport <= sr->port_max);
			bool sp_ok = (sport >= sr->port_min && sport <= sr->port_max);

			if (!dp_ok && !sp_ok)
				continue;
		}
		if (sr->min_len && len < sr->min_len)
			continue;
		if (sr->max_len && len > sr->max_len)
			continue;
		for (j = 0; j < sr->n_bytes; j++) {
			if (sr->bytes[j].offset >= len ||
			    payload[sr->bytes[j].offset] != sr->bytes[j].value)
				break;
		}
		if (j < sr->n_bytes)
			continue;
		if (sr->lit_len && !dpi_memmem(payload, len, sr->literal, sr->lit_len))
			continue;

		res->matched = true;
		res->cos = sr->cos & 0x7;
		res->source = (sr->n_bytes || sr->lit_len) ? DPI_SRC_OAF_BYTES : DPI_SRC_PORT_SIG;
		res->app_slot = sr->app_slot;
		return;
	}
}
