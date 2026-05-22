#!/bin/bash
set -e

# ==============================================
# WireGuard Server Setup (Ubuntu/Debian)
# Германия -> MikroTik VPN для Telegram/Discord/YouTube
# ==============================================

SERVER_PUBLIC_IP=138.124.229.53
SERVER_PORT=51820
WG_NETWORK="10.0.0.1/24"
WG_IFACE="wg0"

echo "=== Установка WireGuard ==="
apt update
apt install -y wireguard qrencode

echo "=== Генерация ключей сервера ==="
mkdir -p /etc/wireguard
wg genkey | tee /etc/wireguard/server.key | wg pubkey > /etc/wireguard/server.key.pub
chmod 600 /etc/wireguard/server.key

SERVER_PRIV=$(cat /etc/wireguard/server.key)
SERVER_PUB=$(cat /etc/wireguard/server.key.pub)

echo "=== Создание конфига сервера ==="
cat > /etc/wireguard/$WG_IFACE.conf << EOF
[Interface]
PrivateKey = $SERVER_PRIV
Address = $WG_NETWORK
ListenPort = $SERVER_PORT
MTU = 1420

# Сохраняем NAT для трафика клиентов
PostUp = iptables -t nat -A POSTROUTING -s 10.0.0.0/24 -o $(ip route get 1.1.1.1 | awk '{print $5}') -j MASQUERADE
PostUp = ip6tables -t nat -A POSTROUTING -s fd00::/64 -o $(ip route get 1.1.1.1 | awk '{print $5}') -j MASQUERADE 2>/dev/null || true
PostUp = sysctl -w net.ipv4.ip_forward=1
PostDown = iptables -t nat -D POSTROUTING -s 10.0.0.0/24 -o $(ip route get 1.1.1.1 | awk '{print $5}') -j MASQUERADE
PostDown = ip6tables -t nat -D POSTROUTING -s fd00::/64 -o $(ip route get 1.1.1.1 | awk '{print $5}') -j MASQUERADE 2>/dev/null || true

# MikroTik peer (добавится после ввода ключа):
# [Peer]
# PublicKey = <MIKROTIK_PUBLIC_KEY>
# AllowedIPs = 10.0.0.2/32
EOF

echo "=== Включаем IP Forwarding ==="
sysctl -w net.ipv4.ip_forward=1
echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf

echo "=== Запускаем WireGuard ==="
systemctl enable wg-quick@$WG_IFACE
systemctl start wg-quick@$WG_IFACE

echo ""
echo "============================================"
echo "  СЕРВЕР НАСТРОЕН!"
echo "============================================"
echo ""
echo "Публичный IP сервера: $SERVER_PUBLIC_IP"
echo "Порт: $SERVER_PORT"
echo ""
echo "Публичный ключ сервера (вставь в MikroTik):"
echo "$SERVER_PUB"
echo ""
echo "Сгенерируй QR-код для ключа:"
qrencode -t ansiutf8 <<< "$SERVER_PUB" 2>/dev/null || true
echo ""
echo "=== ДАЛЕЕ ==="
echo "1. Настрой MikroTik (см. mikrotik-config.rsc)"
echo "2. После получения публичного ключа MikroTik выполни:"
echo ""
echo "   sudo nano /etc/wireguard/wg0.conf"
echo "   # Добавь блок [Peer]:"
echo "   [Peer]"
echo "   PublicKey = <MIKROTIK_PUBLIC_KEY>"
echo "   AllowedIPs = 10.0.0.2/32"
echo ""
echo "   sudo systemctl restart wg-quick@wg0"
echo ""
echo "Или выполни одной командой:"
echo "   wg set wg0 peer <MIKROTIK_PUBLIC_KEY> allowed-ips 10.0.0.2/32"
echo "   wg-quick save wg0"
echo "============================================"
