#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# set -x

# reload nftables ourself to keep DDoS set content (instead using the generic stop/start logic)

set -euf
export LANG=C.utf8
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"

type nft >/dev/null

new=/etc/nftables.conf
tmp=/var/lib/nftables/reload

nft -c -f $new && \
  {
    cat $new && \
    echo && \
    nft list set inet ingress_filter ddos_v4 && \
    echo && \
    nft list set inet ingress_filter ddos_v6 && \
    echo
  } >$tmp && \
  nft -c -f $tmp && \
  nft -f $tmp && \
  rm $tmp
