import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:athletitrack/models/post.dart';
import 'package:athletitrack/services/api_service.dart';

// Events
abstract class PostEvent extends Equatable {
  const PostEvent();
  @override
  List<Object?> get props => [];
}

class LoadPosts extends PostEvent {
  final String teamId;
  const LoadPosts({required this.teamId});
  @override
  List<Object?> get props => [teamId];
}
class LoadFeed extends PostEvent {
  final String teamId;
  const LoadFeed({required this.teamId});
  @override
  List<Object?> get props => [teamId];
}
class CreatePostRequested extends PostEvent {
  final String teamId;
  final String type;
  final String? title;
  final String? description;
  final String? date;
  final String? startTime;
  final String? endTime;
  final List<int>? daysOfWeek;
  final String? skillLevelFilter;
  final bool? confirmOverwrite;
  const CreatePostRequested({
    required this.teamId,
    required this.type,
    this.title,
    this.description,
    this.date,
    this.startTime,
    this.endTime,
    this.daysOfWeek,
    this.skillLevelFilter,
    this.confirmOverwrite,
  });
  @override
  List<Object?> get props => [teamId, type];
}
class DeletePostRequested extends PostEvent {
  final String postId;
  const DeletePostRequested({required this.postId});
  @override
  List<Object?> get props => [postId];
}

// States
abstract class PostState extends Equatable {
  const PostState();
  @override
  List<Object?> get props => [];
}

class PostInitial extends PostState {}
class PostLoading extends PostState {}
class PostsLoaded extends PostState {
  final List<Post> posts;
  final bool isFeed;
  const PostsLoaded({required this.posts, this.isFeed = false});
  @override
  List<Object?> get props => [posts, isFeed];
}
class PostOperationSuccess extends PostState {
  final String message;
  const PostOperationSuccess({required this.message});
  @override
  List<Object?> get props => [message];
}
class PostOverwriteRequired extends PostState {
  final String message;
  const PostOverwriteRequired({required this.message});
  @override
  List<Object?> get props => [message];
}
class PostError extends PostState {
  final String message;
  const PostError({required this.message});
  @override
  List<Object?> get props => [message];
}

// BLoC
class PostBloc extends Bloc<PostEvent, PostState> {
  final ApiService _api = ApiService();

  PostBloc() : super(PostInitial()) {
    on<LoadPosts>(_onLoadPosts);
    on<LoadFeed>(_onLoadFeed);
    on<CreatePostRequested>(_onCreatePost);
    on<DeletePostRequested>(_onDeletePost);
  }

  Future<void> _onLoadPosts(LoadPosts event, Emitter<PostState> emit) async {
    emit(PostLoading());
    try {
      _api.initialize();
      final result = await _api.getPosts(event.teamId);

      if (result['success'] == true) {
        final posts = (result['data'] as List)
            .map((p) => Post.fromJson(p))
            .toList();
        emit(PostsLoaded(posts: posts));
      } else {
        emit(PostError(message: result['message'] ?? 'Failed to load posts'));
      }
    } catch (e) {
      emit(PostError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onLoadFeed(LoadFeed event, Emitter<PostState> emit) async {
    emit(PostLoading());
    try {
      _api.initialize();
      final result = await _api.getAthleteFeed(event.teamId);

      if (result['success'] == true) {
        final posts = (result['data'] as List)
            .map((p) => Post.fromJson(p))
            .toList();
        emit(PostsLoaded(posts: posts, isFeed: true));
      } else {
        emit(PostError(message: result['message'] ?? 'Failed to load feed'));
      }
    } catch (e) {
      emit(PostError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onCreatePost(CreatePostRequested event, Emitter<PostState> emit) async {
    emit(PostLoading());
    try {
      final result = await _api.createPost(
        teamId: event.teamId,
        type: event.type,
        title: event.title,
        description: event.description,
        date: event.date,
        startTime: event.startTime,
        endTime: event.endTime,
        daysOfWeek: event.daysOfWeek,
        skillLevelFilter: event.skillLevelFilter,
        confirmOverwrite: event.confirmOverwrite,
      );

      if (result['success'] == true) {
        if (result['data']?['requires_confirmation'] == true) {
          emit(PostOverwriteRequired(message: result['data']['message']));
        } else {
          emit(PostOperationSuccess(message: 'Post created successfully'));
          add(LoadPosts(teamId: event.teamId));
        }
      } else {
        emit(PostError(message: result['message'] ?? 'Failed to create post'));
      }
    } catch (e) {
      emit(PostError(message: 'Network error. Please try again.'));
    }
  }

  Future<void> _onDeletePost(DeletePostRequested event, Emitter<PostState> emit) async {
    try {
      final result = await _api.deletePost(event.postId);
      if (result['success'] == true) {
        emit(PostOperationSuccess(message: 'Post deleted'));
      } else {
        emit(PostError(message: result['message'] ?? 'Failed to delete'));
      }
    } catch (e) {
      emit(PostError(message: 'Network error'));
    }
  }
}
