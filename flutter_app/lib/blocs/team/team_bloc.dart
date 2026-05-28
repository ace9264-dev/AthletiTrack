import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:athletitrack/models/team.dart';
import 'package:athletitrack/services/api_service.dart';

// Events
abstract class TeamEvent extends Equatable {
  const TeamEvent();
  @override
  List<Object?> get props => [];
}

class LoadTeams extends TeamEvent {}
class CreateTeamRequested extends TeamEvent {
  final String name;
  final String? description;
  final String? category;
  const CreateTeamRequested({required this.name, this.description, this.category});
  @override
  List<Object?> get props => [name, description, category];
}
class JoinTeamRequested extends TeamEvent {
  final String teamCode;
  const JoinTeamRequested({required this.teamCode});
  @override
  List<Object?> get props => [teamCode];
}
class RefreshTeams extends TeamEvent {}

// States
abstract class TeamState extends Equatable {
  const TeamState();
  @override
  List<Object?> get props => [];
}

class TeamInitial extends TeamState {}
class TeamLoading extends TeamState {}
class TeamsLoaded extends TeamState {
  final List<Team> teams;
  const TeamsLoaded({required this.teams});
  @override
  List<Object?> get props => [teams];
}
class TeamOperationSuccess extends TeamState {
  final String message;
  const TeamOperationSuccess({required this.message});
  @override
  List<Object?> get props => [message];
}
class TeamError extends TeamState {
  final String message;
  const TeamError({required this.message});
  @override
  List<Object?> get props => [message];
}

// BLoC
class TeamBloc extends Bloc<TeamEvent, TeamState> {
  final ApiService _api = ApiService();

  TeamBloc() : super(TeamInitial()) {
    on<LoadTeams>(_onLoadTeams);
    on<CreateTeamRequested>(_onCreateTeam);
    on<JoinTeamRequested>(_onJoinTeam);
    on<RefreshTeams>(_onLoadTeams);
  }

  Future<void> _onLoadTeams(TeamEvent event, Emitter<TeamState> emit) async {
    emit(TeamLoading());
    try {
      _api.initialize();
      final result = await _api.getTeams();

      if (result['success'] == true) {
        final teams = (result['data'] as List)
            .map((t) => Team.fromJson(t))
            .toList();
        emit(TeamsLoaded(teams: teams));
      } else {
        emit(TeamError(message: result['message'] ?? 'Failed to load teams'));
      }
    } catch (e) {
      emit(TeamError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onCreateTeam(CreateTeamRequested event, Emitter<TeamState> emit) async {
    emit(TeamLoading());
    try {
      final result = await _api.createTeam(
        name: event.name,
        description: event.description,
        category: event.category,
      );

      if (result['success'] == true) {
        emit(TeamOperationSuccess(message: 'Team created successfully'));
        add(LoadTeams());
      } else {
        emit(TeamError(message: result['message'] ?? 'Failed to create team'));
      }
    } catch (e) {
      emit(TeamError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onJoinTeam(JoinTeamRequested event, Emitter<TeamState> emit) async {
    emit(TeamLoading());
    try {
      final result = await _api.joinTeam(event.teamCode);

      if (result['success'] == true) {
        emit(TeamOperationSuccess(message: 'Join request sent to coach'));
        add(LoadTeams());
      } else {
        emit(TeamError(message: result['message'] ?? 'Failed to join team'));
      }
    } catch (e) {
      emit(TeamError(message: 'Network error. Please try again.'));
    }
  }
}
