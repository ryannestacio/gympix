import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

final portalApiProvider = Provider((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return PortalApi(client);
});

class PortalApi {
  PortalApi(this.client);
  final http.Client client;
  static final _url = Uri.parse(
    const String.fromEnvironment(
      'PORTAL_URL',
      defaultValue: 'https://us-central1-gympixapp.cloudfunctions.net/portal',
    ),
  );

  Future<Map<String, dynamic>?> request(
    Map<String, String> payload, {
    String? idToken,
  }) async {
    final response = await client
        .post(
          _url,
          headers: {
            'Content-Type': 'application/json',
            if (idToken != null) 'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode == 401) return null;
    if (response.statusCode != 200) throw const FormatException();
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
