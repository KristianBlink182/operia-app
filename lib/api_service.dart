import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/property_model.dart';
import '../config/api_config.dart';

class ApiService {
  static const String baseUrl = ApiConfig.baseUrl;

  // 1. Obtener Inmuebles
  static Future<List<Property>> getProperties({String? district}) async {
    try {
      var urlStr = '$baseUrl?action=get_properties';
      if (district != null && district.isNotEmpty) {
        urlStr += '&district=${Uri.encodeComponent(district)}';
      }
      final response = await http.get(Uri.parse(urlStr), headers: ApiConfig.headers);

      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);
        List list = [];
        if (data is Map && data.containsKey('data')) {
          list = data['data'];
        } else if (data is Map && data.containsKey('properties')) {
          list = data['properties'];
        } else if (data is List) {
          list = data;
        }
        return list.map((item) => Property.fromJson(item)).toList();
      }
      return [];
    } catch (e) {
      print('Error al cargar propiedades: $e');
      return [];
    }
  }

  // 2. Obtener Requerimientos del Módulo BUSCO 50/50
  static Future<List<dynamic>> getRequirements() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl?action=get_requirements'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);
        if (data is Map && data.containsKey('requirements')) {
          return data['requirements'];
        } else if (data is List) {
          return data;
        }
      }
      return [];
    } catch (e) {
      print('Error al cargar requerimientos: $e');
      return [];
    }
  }
}