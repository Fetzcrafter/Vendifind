import 'dart:io';

/// Ob eine Adresse für andere Geräte im selben WLAN/LAN taugt.
/// Mobilfunk- und VPN-Schnittstellen haben oft auch private Adressen, sind aber nicht erreichbar.
bool isLanAddress(String interface, String ip) {
  if (RegExp(r'^(rmnet|ccmni|pdp|wwan|tun|tap|ppp|dummy|v4-|clat|docker|veth)',
          caseSensitive: false)
      .hasMatch(interface)) {
    return false;
  }
  return RegExp(r'^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)').hasMatch(ip);
}

/// Adressen zum Eintragen in der App, das übliche Heimnetz (192.168.…) zuerst.
Future<List<String>> lanAddresses(int port) async {
  final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
  final ips = [
    for (final i in interfaces)
      for (final a in i.addresses)
        if (isLanAddress(i.name, a.address)) a.address,
  ]..sort((a, b) => (a.startsWith('192.168.') ? 0 : 1) - (b.startsWith('192.168.') ? 0 : 1));
  return [for (final ip in ips) 'http://$ip:$port'];
}
