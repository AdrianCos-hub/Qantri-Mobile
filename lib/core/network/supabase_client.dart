import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';

SupabaseClient get supabaseClient => SupabaseService.instance.client;
