import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthControllerState {
  final UserEntity? user;
  final bool isInitializing;
  final bool isLoading;
  final String? errorMessage;
  final String? infoMessage;

  const AuthControllerState({
    this.user,
    this.isInitializing = true,
    this.isLoading = false,
    this.errorMessage,
    this.infoMessage,
  });

  bool get isAuthenticated => user != null;

  AuthControllerState copyWith({
    UserEntity? user,
    bool clearUser = false,
    bool? isInitializing,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AuthControllerState(
      user: clearUser ? null : (user ?? this.user),
      isInitializing: isInitializing ?? this.isInitializing,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl();
});

final authRefreshListenableProvider = Provider<ChangeNotifier>((ref) {
  final notifier = AuthRouterRefreshNotifier();
  ref.onDispose(notifier.dispose);
  return notifier;
});

class AuthRouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthControllerState>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  final routerRefresh =
      ref.watch(authRefreshListenableProvider) as AuthRouterRefreshNotifier;
  return AuthController(repo, routerRefresh);
});

class AuthController extends StateNotifier<AuthControllerState> {
  final AuthRepository _repository;
  final AuthRouterRefreshNotifier _routerRefresh;
  StreamSubscription<AuthState>? _authSub;

  AuthController(this._repository, this._routerRefresh)
      : super(const AuthControllerState()) {
    _init();
  }

  Future<void> _init() async {
    await refreshProfile();
    _authSub = _repository.onAuthStateChange.listen((authState) async {
      switch (authState.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.tokenRefreshed:
        case AuthChangeEvent.userUpdated:
        case AuthChangeEvent.initialSession:
          if (authState.session != null) {
            await refreshProfile();
          } else {
            state = state.copyWith(
              clearUser: true,
              isInitializing: false,
              isLoading: false,
            );
            _routerRefresh.trigger();
          }
          break;
        case AuthChangeEvent.signedOut:
          state = state.copyWith(
            clearUser: true,
            isInitializing: false,
            isLoading: false,
            clearError: true,
          );
          _routerRefresh.trigger();
          break;
        default:
          break;
      }
    });
  }

  Future<void> refreshProfile() async {
    try {
      final profile = await _repository.getCurrentUserProfile();
      state = state.copyWith(
        user: profile,
        clearUser: profile == null,
        isInitializing: false,
        clearError: true,
      );
      _routerRefresh.trigger();
    } catch (e) {
      state = state.copyWith(
        isInitializing: false,
        errorMessage: e.toString(),
      );
      _routerRefresh.trigger();
    }
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final user = await _repository.signInWithEmail(
        email: email,
        password: password,
      );
      state = state.copyWith(
        user: user,
        isLoading: false,
        isInitializing: false,
      );
      _routerRefresh.trigger();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? storeName,
    String? storePhone,
    String? businessType,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final outcome = await _repository.signUpWithEmail(
        email: email,
        password: password,
        fullName: fullName,
        role: role,
        storeName: storeName,
        storePhone: storePhone,
        businessType: businessType,
      );
      if (outcome.requiresEmailConfirmation) {
        state = state.copyWith(
          isLoading: false,
          infoMessage:
              'Registrasi berhasil! Silakan cek kotak masuk email Anda untuk verifikasi sebelum masuk.',
        );
        return true;
      }
      state = state.copyWith(
        user: outcome.user,
        isLoading: false,
        isInitializing: false,
        infoMessage: role == 'admin'
            ? 'Akun mitra & toko berhasil dibuat (Free Trial 7 hari aktif).'
            : 'Akun berhasil dibuat dan masuk otomatis.',
      );
      _routerRefresh.trigger();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final user = await _repository.signInWithGoogle();
      if (user != null) {
        state = state.copyWith(
          user: user,
          isLoading: false,
          isInitializing: false,
        );
        _routerRefresh.trigger();
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      await _repository.signOut();
      state = state.copyWith(
        clearUser: true,
        isLoading: false,
      );
      _routerRefresh.trigger();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearInfo: true);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
