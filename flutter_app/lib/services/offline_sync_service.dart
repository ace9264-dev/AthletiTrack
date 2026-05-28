import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive/hive.dart';
import 'package:athletitrack/services/api_service.dart';
import 'package:uuid/uuid.dart';

class OfflineSyncService {
  static final OfflineSyncService _instance = OfflineSyncService._internal();
  factory OfflineSyncService() => _instance;
  OfflineSyncService._internal();

  late Box _queueBox;
  late Box _cacheBox;
  final ApiService _api = ApiService();
  final _uuid = const Uuid();

  Future<void> initialize() async {
    _queueBox = Hive.box('offline_queue');
    _cacheBox = Hive.box('cache');
    _api.initialize();

    // Listen for connectivity changes
    Connectivity().onConnectivityChanged.listen((result) {
      if (result != ConnectivityResult.none) {
        processQueue();
      }
    });
  }

  bool get isOnline {
    // Will be updated by connectivity listener
    return true;
  }

  Future<void> cacheData(String key, dynamic data) async {
    await _cacheBox.put(key, jsonEncode({
      'data': data,
      'timestamp': DateTime.now().toIso8601String(),
    }));
  }

  Future<dynamic> getCachedData(String key) async {
    final cached = _cacheBox.get(key);
    if (cached != null) {
      final decoded = jsonDecode(cached);
      return decoded['data'];
    }
    return null;
  }

  Future<void> clearCache(String pattern) async {
    final keys = _cacheBox.keys.where((k) => k.toString().startsWith(pattern));
    for (final key in keys) {
      await _cacheBox.delete(key);
    }
  }

  Future<String> queueAction({
    required String endpoint,
    required Map<String, dynamic> payload,
  }) async {
    final jobId = _uuid.v4();
    final job = {
      'client_job_id': jobId,
      'endpoint': endpoint,
      'payload': payload,
      'created_at': DateTime.now().toIso8601String(),
      'status': 'pending',
    };

    await _queueBox.put(jobId, jsonEncode(job));
    return jobId;
  }

  Future<void> processQueue() async {
    final pendingJobs = _queueBox.values
        .map((j) => jsonDecode(j))
        .where((j) => j['status'] == 'pending')
        .toList();

    if (pendingJobs.isEmpty) return;

    try {
      final results = await _api.processSyncQueue(
        pendingJobs.map((j) => {
          'client_job_id': j['client_job_id'],
          'endpoint': j['endpoint'],
          'payload': j['payload'],
        }).toList(),
      );

      if (results['success'] == true) {
        final jobResults = results['data'] as List;
        for (final result in jobResults) {
          final jobId = result['client_job_id'];
          if (result['status'] == 'success' || result['status'] == 'skipped') {
            await _queueBox.delete(jobId);
          } else {
            final job = jsonDecode(_queueBox.get(jobId));
            job['status'] = 'failed';
            job['error'] = result['message'];
            await _queueBox.put(jobId, jsonEncode(job));
          }
        }
      }
    } catch (e) {
      // Keep jobs in queue for retry
    }
  }

  List<Map<String, dynamic>> getPendingJobs() {
    return _queueBox.values
        .map((j) => jsonDecode(j) as Map<String, dynamic>)
        .where((j) => j['status'] == 'pending')
        .toList();
  }

  Future<void> clearFailedJobs() async {
    final failedKeys = _queueBox.keys.where((key) {
      final job = jsonDecode(_queueBox.get(key));
      return job['status'] == 'failed';
    });

    for (final key in failedKeys) {
      await _queueBox.delete(key);
    }
  }
}
