import 'locale_headers.dart';
import '../config/app_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

const chatMarket = 'intl';

/// API Service for SEASONS
/// Handles all backend communication with retry logic, caching, and error handling

class ApiService {
  late final Dio _dio;
  final String baseUrl;
  final String? authToken;
  
  ApiService({
    this.baseUrl = AppConfig.apiBaseUrl,
    this.authToken,
  }) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          ...LocaleHeaders.values,
          if (authToken != null) 'Authorization': 'Bearer $authToken',
        },
      ),
    );
    
    // Add interceptors
    _dio.interceptors.addAll([
      _LoggingInterceptor(),
      _RetryInterceptor(this),
    ]);
  }
  
  void updateAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }
  
  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }
  
  // ===================
  // Health
  // ===================
  
  Future<Map<String, dynamic>> healthCheck() async {
    final response = await _dio.get('/health');
    return response.data;
  }
  
  // ===================
  // Chat
  // ===================
  
  Future<ChatResponse> sendChat({
    required String prompt,
    String? conversationId,
    String? userId,
    String? model,
  }) async {
    final response = await _dio.post(
      '/ai/chat',
      data: {
        'prompt': prompt,
        'market': chatMarket,
        if (conversationId != null) 'conversation_id': conversationId,
        if (userId != null) 'user_id': userId,
        if (model != null) 'model': model,
      },
    );
    return ChatResponse.fromJson(response.data);
  }
  
  Stream<String> streamChat(String prompt, {String? conversationId}) async* {
    final response = await _dio.post<ResponseBody>(
      '/ai/chat/stream',
      data: {
        'prompt': prompt,
        'market': chatMarket,
        if (conversationId != null) 'conversation_id': conversationId,
      },
      options: Options(responseType: ResponseType.stream),
    );
    
    final stream = response.data?.stream;
    if (stream != null) {
      await for (final chunk in stream) {
        yield String.fromCharCodes(chunk);
      }
    }
  }
  
  // ===================
  // Daily Insight
  // ===================
  
  Future<DailyInsightResponse> getDailyInsight({
    required String userId,
    required String season,
  }) async {
    final response = await _dio.post(
      '/ai/daily-insight',
      queryParameters: {
        'user_id': userId,
        'season': season,
      },
    );
    return DailyInsightResponse.fromJson(response.data);
  }
  
  // ===================
  // Reflection
  // ===================
  
  /// 保存今日反思 = 写一条日记（服务端同时记一次打卡）。mood/energy/sleep 为 1–5 分。
  Future<void> submitReflection({
    required String userId,
    required int mood,
    required int energy,
    required int sleepQuality,
    String? notes,
    List<String> tags = const [],
  }) async {
    await _dio.post(
      '/api/v1/journal/entry',
      data: {
        'user_id': userId,
        'mood': mood,
        'energy': energy,
        'sleep_quality': sleepQuality,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        if (tags.isNotEmpty) 'tags': tags,
      },
    );
  }

  /// 日记历史。路径里的用户 id 必须是当前登录账号本人（服务端按令牌核对），不能写死。
  Future<List<ReflectionResponse>> getReflections(String userId, {int limit = 30}) async {
    final response = await _dio.get(
      '/api/v1/journal/entries/${Uri.encodeComponent(userId)}',
      queryParameters: {'limit': limit},
    );
    final body = response.data;
    final inner = body is Map && body['data'] is Map ? body['data'] as Map : body;
    final list = inner is Map ? inner['entries'] : null;
    if (list is! List) return const [];
    return list.whereType<Map>().map((e) => ReflectionResponse.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// 近 7 天的周度洞察（服务端按记录计算平均值与趋势；没有记录时 entries_count 为 0）。
  Future<WeeklyReflectionResponse> getWeeklyReflection({required String userId}) async {
    final response = await _dio.get('/api/v1/journal/insights/${Uri.encodeComponent(userId)}');
    final body = response.data;
    final inner = body is Map && body['data'] is Map ? body['data'] as Map : body;
    return WeeklyReflectionResponse.fromJson(Map<String, dynamic>.from(inner as Map));
  }
  
  // ===================
  // Content
  // ===================
  
  Future<List<ContentResponse>> getContentList({
    String? type,
    String? season,
    int page = 1,
    int limit = 20,
  }) async {
    final response = await _dio.get(
      '/api/v1/contents',
      queryParameters: {
        if (type != null) 'type': type,
        if (season != null) 'season': season,
        'page': page,
        'limit': limit,
      },
    );
    return (response.data as List)
        .map((e) => ContentResponse.fromJson(e))
        .toList();
  }
  
  Future<ContentResponse> getContentDetail(String contentId) async {
    final response = await _dio.get('/api/v1/contents');
    return ContentResponse.fromJson(response.data);
  }
  
  // ===================
  // Seasons
  // ===================
  
  Future<SeasonResponse> getCurrentSeason(String userId) async {
    final response = await _dio.get(
      '/api/v1/solar-terms/current',
      queryParameters: {'user_id': userId},
    );
    return SeasonResponse.fromJson(response.data);
  }
  
  Future<List<SeasonResponse>> getSeasons() async {
    final response = await _dio.get('/api/v1/solar-terms');
    return (response.data as List)
        .map((e) => SeasonResponse.fromJson(e))
        .toList();
  }
  
  // ===================
  // User
  // ===================
  
  Future<UserResponse> getUserProfile(String userId) async {
    final response = await _dio.get('/api/v1/user/profile$userId');
    return UserResponse.fromJson(response.data);
  }
  
  Future<void> updateUserProfile({
    required String userId,
    String? name,
    String? avatarUrl,
    Map<String, dynamic>? preferences,
  }) async {
    await _dio.put(
      '/api/v1/user/profile$userId',
      data: {
        if (name != null) 'name': name,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
        if (preferences != null) 'preferences': preferences,
      },
    );
  }
  
  // ===================
  // Models
  // ===================
  
  Future<List<ModelInfo>> listModels() async {
    final response = await _dio.get('/models');
    return (response.data as List)
        .map((e) => ModelInfo.fromJson(e))
        .toList();
  }


  // ===================
  // SEASONS International API
  // ===================

  /// Get full dashboard: greeting, insight, ritual, suggestions
  Future<Map<String, dynamic>> getIntlDashboard({
    String hemisphere = 'north',
    String? mood,
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/home/dashboard',
      queryParameters: {
        'hemisphere': hemisphere,
        if (mood != null) 'mood': mood,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get daily insight
  Future<Map<String, dynamic>> getIntlDailyInsight({
    String hemisphere = 'north',
    String? mood,
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/home/daily-insight',
      queryParameters: {
        'hemisphere': hemisphere,
        if (mood != null) 'mood': mood,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get 3 gentle suggestions
  Future<Map<String, dynamic>> getIntlRecommendations({
    String hemisphere = 'north',
    String? timeOfDay,
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/home/recommendations',
      queryParameters: {
        'hemisphere': hemisphere,
        if (timeOfDay != null) 'time_of_day': timeOfDay,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get current season
  Future<Map<String, dynamic>> getIntlCurrentSeason({
    String hemisphere = 'north',
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/seasons/current',
      queryParameters: {'hemisphere': hemisphere},
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get full season content
  Future<Map<String, dynamic>> getIntlSeasonContent(String season) async {
    final response = await _dio.get('/api/v1/intl/seasons/$season');
    return response.data as Map<String, dynamic>;
  }

  /// Get season ritual
  Future<Map<String, dynamic>> getIntlSeasonRitual(
    String season, {
    String timeOfDay = 'morning',
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/seasons/$season/ritual',
      queryParameters: {'time_of_day': timeOfDay},
    );
    return response.data as Map<String, dynamic>;
  }

  /// Log a reflection
  Future<Map<String, dynamic>> postIntlReflection({
    required String mood,
    required int energy,
    double? sleepHours,
    String? sleepQuality,
    String? note,
    List<String>? tags,
  }) async {
    final response = await _dio.post(
      '/api/v1/intl/reflection',
      data: {
        'mood': mood,
        'energy': energy,
        if (sleepHours != null) 'sleep_hours': sleepHours,
        if (sleepQuality != null) 'sleep_quality': sleepQuality,
        if (note != null) 'note': note,
        if (tags != null) 'tags': tags,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get reflection prompt
  Future<Map<String, dynamic>> getIntlReflectionPrompt({
    String season = 'spring',
    String timeOfDay = 'evening',
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/reflection/prompt',
      queryParameters: {
        'season': season,
        'time_of_day': timeOfDay,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get weekly reflection summary
  Future<Map<String, dynamic>> getIntlWeeklySummary() async {
    final response = await _dio.get('/api/v1/intl/reflection/weekly');
    return response.data as Map<String, dynamic>;
  }

  /// Get mood trend
  Future<Map<String, dynamic>> getIntlMoodTrend({int days = 14}) async {
    final response = await _dio.get(
      '/api/v1/intl/reflection/trend',
      queryParameters: {'days': days},
    );
    return response.data as Map<String, dynamic>;
  }

  /// Get season-aware greeting
  Future<Map<String, dynamic>> getIntlGreeting({
    String hemisphere = 'north',
    String? timeOfDay,
  }) async {
    final response = await _dio.get(
      '/api/v1/intl/greeting',
      queryParameters: {
        'hemisphere': hemisphere,
        if (timeOfDay != null) 'time_of_day': timeOfDay,
      },
    );
    return response.data as Map<String, dynamic>;
  }


}

/// Response Models

class ChatResponse {
  final String text;
  final String tone;
  final List<String> suggestions;
  final FollowUp? followUp;
  final String safetyFlag;
  final String model;
  final int tokensUsed;
  final int latencyMs;
  
  ChatResponse.fromJson(Map<String, dynamic> json)
      : text = json['text'] ?? '',
        tone = json['tone'] ?? 'calm',
        suggestions = (json['suggestions'] as List?)?.cast<String>() ?? [],
        followUp = json['follow_up'] != null 
            ? FollowUp.fromJson(json['follow_up']) 
            : null,
        safetyFlag = json['safety_flag'] ?? 'none',
        model = json['model'] ?? '',
        tokensUsed = json['tokens_used'] ?? 0,
        latencyMs = json['latency_ms'] ?? 0;
}

class FollowUp {
  final int inDays;
  final String intent;
  
  FollowUp.fromJson(Map<String, dynamic> json)
      : inDays = json['in_days'] ?? 2,
        intent = json['intent'] ?? '';
}

class DailyInsightResponse {
  final String text;
  final String season;
  final DateTime generatedAt;
  
  DailyInsightResponse.fromJson(Map<String, dynamic> json)
      : text = json['text'] ?? '',
        season = json['season'] ?? '',
        generatedAt = DateTime.tryParse(json['generated_at'] ?? '') ?? DateTime.now();
}

class ReflectionResponse {
  final String id;
  final DateTime date;
  final int mood;
  final int energy;
  final int sleepQuality;
  final String? notes;

  ReflectionResponse.fromJson(Map<String, dynamic> json)
      : id = '${json['entry_id'] ?? json['id'] ?? ''}',
        date = DateTime.tryParse('${json['date'] ?? ''}') ?? DateTime.now(),
        mood = (json['mood'] as num?)?.toInt() ?? 0,
        energy = (json['energy'] as num?)?.toInt() ?? 0,
        sleepQuality = (json['sleep_quality'] as num?)?.toInt() ?? 0,
        notes = json['notes'] as String?;
}

class WeeklyReflectionResponse {
  final int entriesCount;
  final double avgMood;
  final double avgEnergy;
  final double avgSleepQuality;
  final String trend;
  final String? trendMessage;
  final String? pattern;
  final List<String> recommendations;

  WeeklyReflectionResponse.fromJson(Map<String, dynamic> json)
      : entriesCount = (json['entries_count'] as num?)?.toInt() ?? 0,
        avgMood = (json['avg_mood'] as num?)?.toDouble() ?? 0,
        avgEnergy = (json['avg_energy'] as num?)?.toDouble() ?? 0,
        avgSleepQuality = (json['avg_sleep_quality'] as num?)?.toDouble() ?? 0,
        trend = '${json['trend'] ?? 'no_data'}',
        trendMessage = json['trend_message'] as String?,
        pattern = json['tcm_pattern'] as String?,
        recommendations = (json['recommendations'] as List?)?.map((e) => '$e').toList() ?? const [];
}

class ContentResponse {
  final String id;
  final String title;
  final String description;
  final String type;
  final String? videoUrl;
  final String? imageUrl;
  final String? audioUrl;
  final int? durationSeconds;
  final List<String> tags;
  final bool isPremium;
  
  ContentResponse.fromJson(Map<String, dynamic> json)
      : id = json['id'] ?? '',
        title = json['title'] ?? '',
        description = json['description'] ?? '',
        type = json['type'] ?? '',
        videoUrl = json['video_url'],
        imageUrl = json['image_url'],
        audioUrl = json['audio_url'],
        durationSeconds = json['duration_seconds'],
        tags = (json['tags'] as List?)?.cast<String>() ?? [],
        isPremium = json['is_premium'] ?? false;
}

class SeasonResponse {
  final String name;
  final String insight;
  final List<String> foodSuggestions;
  final List<String> stretchRoutines;
  final List<String> sleepRituals;
  
  SeasonResponse.fromJson(Map<String, dynamic> json)
      : name = json['name'] ?? '',
        insight = json['insight'] ?? '',
        foodSuggestions = (json['food_suggestions'] as List?)?.cast<String>() ?? [],
        stretchRoutines = (json['stretch_routines'] as List?)?.cast<String>() ?? [],
        sleepRituals = (json['sleep_rituals'] as List?)?.cast<String>() ?? [];
}

class UserResponse {
  final String id;
  final String email;
  final String? name;
  final String? avatarUrl;
  final String? country;
  final String subscription;
  final DateTime createdAt;
  
  UserResponse.fromJson(Map<String, dynamic> json)
      : id = json['id'] ?? '',
        email = json['email'] ?? '',
        name = json['name'],
        avatarUrl = json['avatar_url'],
        country = json['country'],
        subscription = json['subscription'] ?? 'free',
        createdAt = DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now();
}

class ModelInfo {
  final String id;
  final String provider;
  final String cost;
  final String speed;
  
  ModelInfo.fromJson(Map<String, dynamic> json)
      : id = json['id'] ?? '',
        provider = json['provider'] ?? '',
        cost = json['cost'] ?? 'medium',
        speed = json['speed'] ?? 'medium';
}

/// Interceptors

class _LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      print('API Request: ${options.method} ${options.path}');
    }
    handler.next(options);
  }
  
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (kDebugMode) {
      print('API Response: ${response.statusCode} ${response.requestOptions.path}');
    }
    handler.next(response);
  }
  
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      print('API Error: ${err.message} ${err.requestOptions.path}');
    }
    handler.next(err);
  }
}

class _RetryInterceptor extends Interceptor {
  final ApiService _apiService;
  final int _maxRetries;
  
  _RetryInterceptor(this._apiService, {int maxRetries = 3}) : _maxRetries = maxRetries;
  
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (_shouldRetry(err)) {
      for (int i = 0; i < _maxRetries; i++) {
        try {
          await Future.delayed(Duration(seconds: i + 1));
          final response = await _apiService._dio.fetch(err.requestOptions);
          return handler.resolve(response);
        } catch (e) {
          continue;
        }
      }
    }
    handler.next(err);
  }
  
  bool _shouldRetry(DioException err) {
    return err.type == DioExceptionType.connectionTimeout ||
           err.type == DioExceptionType.receiveTimeout ||
           err.type == DioExceptionType.sendTimeout ||
           (err.response?.statusCode != null && err.response!.statusCode! >= 500);
  }
}
