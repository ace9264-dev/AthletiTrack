import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:athletitrack/models/user.dart';
import 'package:athletitrack/services/auth_service.dart';

// Events
abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AppStarted extends AuthEvent {}
class LoginRequested extends AuthEvent {
  final String email;
  final String password;
  const LoginRequested({required this.email, required this.password});
  @override
  List<Object?> get props => [email, password];
}
class RegisterRequested extends AuthEvent {
  final String fullName;
  final String email;
  final String password;
  final String role;
  const RegisterRequested({
    required this.fullName,
    required this.email,
    required this.password,
    required this.role,
  });
  @override
  List<Object?> get props => [fullName, email, password, role];
}
class OTPVerifyRequested extends AuthEvent {
  final String email;
  final String otp;
  final String registrationToken;
  const OTPVerifyRequested({
    required this.email,
    required this.otp,
    required this.registrationToken,
  });
  @override
  List<Object?> get props => [email, otp, registrationToken];
}
class LogoutRequested extends AuthEvent {}

// States
abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}
class AuthLoading extends AuthState {}
class AuthAuthenticated extends AuthState {
  final User user;
  const AuthAuthenticated({required this.user});
  @override
  List<Object?> get props => [user];
}
class AuthUnauthenticated extends AuthState {}
class AuthOTPRequired extends AuthState {
  final String email;
  final String registrationToken;
  const AuthOTPRequired({required this.email, required this.registrationToken});
  @override
  List<Object?> get props => [email, registrationToken];
}
class AuthError extends AuthState {
  final String message;
  final String? errorCode;
  const AuthError({required this.message, this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}

// BLoC
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthService _authService;

  AuthBloc(this._authService) : super(AuthInitial()) {
    on<AppStarted>(_onAppStarted);
    on<LoginRequested>(_onLoginRequested);
    on<RegisterRequested>(_onRegisterRequested);
    on<OTPVerifyRequested>(_onOTPVerifyRequested);
    on<LogoutRequested>(_onLogoutRequested);
  }

  Future<void> _onAppStarted(AppStarted event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _authService.initialize();
      final user = await _authService.getCurrentUser();
      if (user != null) {
        emit(AuthAuthenticated(user: user));
      } else {
        emit(AuthUnauthenticated());
      }
    } catch (e) {
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _onLoginRequested(LoginRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authService.login(
        email: event.email,
        password: event.password,
      );

      if (result['success'] == true) {
        final userData = result['data']['user'];
        final user = User.fromJson(userData);
        await _authService.saveCurrentUser(user);
        emit(AuthAuthenticated(user: user));
      } else {
        emit(AuthError(
          message: result['message'] ?? 'Login failed',
          errorCode: result['error'],
        ));
      }
    } catch (e) {
      emit(AuthError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onRegisterRequested(RegisterRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authService.register(
        fullName: event.fullName,
        email: event.email,
        password: event.password,
        role: event.role,
      );

      if (result['success'] == true) {
        final regToken = result['data']['registration_token'];
        emit(AuthOTPRequired(
          email: event.email,
          registrationToken: regToken,
        ));
      } else {
        emit(AuthError(
          message: result['message'] ?? 'Registration failed',
          errorCode: result['error'],
        ));
      }
    } catch (e) {
      emit(AuthError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onOTPVerifyRequested(OTPVerifyRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authService.verifyOTP(
        email: event.email,
        otp: event.otp,
        registrationToken: event.registrationToken,
      );

      if (result['success'] == true) {
        final userData = result['data']['user'];
        final user = User.fromJson(userData);
        await _authService.saveCurrentUser(user);
        emit(AuthAuthenticated(user: user));
      } else {
        emit(AuthError(
          message: result['message'] ?? 'Verification failed',
          errorCode: result['error'],
        ));
      }
    } catch (e) {
      emit(AuthError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onLogoutRequested(LogoutRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _authService.logout();
    } catch (e) {
      // Ignore errors
    }
    emit(AuthUnauthenticated());
  }
}
