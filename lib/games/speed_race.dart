import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HighwayRacingPage extends StatefulWidget {
  const HighwayRacingPage({super.key, required this.onScore, this.stage = 1});
  final void Function(int) onScore;
  final int stage;

  @override
  State<HighwayRacingPage> createState() => _HighwayRacingPageState();
}

class _HighwayRacingPageState extends State<HighwayRacingPage> {
  final _random = Random();
  Timer? _timer;
  int _lane = 1, _trafficLane = 0, _rivalLane = 2;
  int _score = 0, _rivalScore = 0, _seconds = 45;
  int _nitro = 100, _policeHeat = 0, _driftTicks = 0;
  int _raceDriftCount = 0, _raceControlCount = 0;
  int _garageCredits = 0, _engineLevel = 0, _handlingLevel = 0, _carIndex = 0;
  int _lastReward = 0;
  int _missionProgress = 0, _missionReward = 0;
  int _missionChain = 0;
  int _raceWins = 0;
  int _driverXp = 0, _lastXpReward = 0;
  int _dailyProgress = 0, _dailyLoginReward = 0;
  bool _dailyChallengeClaimed = false;
  String _dailyDateKey = '';
  int _weeklyRaceCount = 0, _weeklyCupPoints = 0;
  int _seasonRaces = 0, _seasonPoints = 0, _seasonWins = 0, _knockoutWins = 0;
  String _seasonPeriodKey = '';
  bool _weeklyRewardClaimed = false;
  String _weeklyPeriodKey = '';
  int _weeklySkillSpeed = 0, _weeklySkillDrift = 0, _weeklySkillControl = 0;
  int _weeklySkillStage = 1, _weeklySkillStreak = 0;
  bool _weeklySkillRewardClaimed = false;
  List<String> _weeklySkillHistory = <String>[];
  List<String> _raceHistory = <String>[];
  List<String> _seasonHistory = <String>[];
  int _allTimeBestScore = 0;
  List<int> _allTimeCarBestScores = List<int>.filled(3, 0);
  List<int> _allTimeCarWins = List<int>.filled(3, 0);
  List<int> _allTimeCarRaceCounts = List<int>.filled(3, 0);
  List<int> _allTimeCarScoreTotals = List<int>.filled(3, 0);
  String _allTimeBestAt = '';
  List<String> _allTimeCarBestAt = List<String>.filled(3, '');
  Set<String> _unlockedAchievements = <String>{};
  bool _missionClaimed = false;
  bool _running = false, _finished = false, _nitroActive = false;
  bool _collisionWarning = false;
  String _message = 'از ترافیک سبقت بگیر و از راننده رقیب جلو بزن.';
  String _coachFeedback = '';
  int _coachGoalsCompleted = 0;
  int _speedDrillProgress = 0, _driftDrillProgress = 0, _controlDrillProgress = 0;
  int _speedDrillBest = 0, _driftDrillBest = 0, _controlDrillBest = 0;
  List<String> _drillRankHistory = <String>[];
  String _weather = 'آفتابی';
  static const _cars = ['اسپرت قرمز', 'کوپه آبی', 'سوپراسپرت مشکی'];
  static const _carUnlockLevels = [1, 3, 5];
  int get _driverLevel => (_driverXp ~/ 100) + 1;
  int get _levelProgress => _driverXp % 100;
  String get _todayKey => DateTime.now().toIso8601String().substring(0, 10);
  String get _seasonKey => DateTime.now().toIso8601String().substring(0, 7);
  String get _seasonRank => _seasonPoints >= 12000 ? 'قهرمان' : _seasonPoints >= 8000 ? 'الماسی' : _seasonPoints >= 4000 ? 'طلایی' : _seasonPoints >= 1500 ? 'نقره‌ای' : 'برنزی';
  int get _leagueTier => _seasonPoints >= 12000 ? 5 : _seasonPoints >= 8000 ? 4 : _seasonPoints >= 4000 ? 3 : _seasonPoints >= 1500 ? 2 : 1;
  int get _nextLeagueTarget => const [0, 1500, 4000, 8000, 12000, 12000][_leagueTier];
  String get _leagueName => const ['','لیگ برنزی','لیگ نقره‌ای','لیگ طلایی','لیگ الماسی','لیگ قهرمانان'][_leagueTier];
  String get _stageRivalTitle => widget.stage >= 10 ? 'قهرمان بزرگراه' : widget.stage >= 7 ? 'استاد جاده' : widget.stage >= 4 ? 'راننده حرفه‌ای' : 'راننده تازه‌کار';
  double get _leagueProgress => _leagueTier == 5 ? 1 : ((_seasonPoints - const [0,0,1500,4000,8000,12000][_leagueTier]) / max(1, _nextLeagueTarget - const [0,0,1500,4000,8000,12000][_leagueTier])).clamp(0.0, 1.0).toDouble();
  String get _weeklyKey {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    return monday.toIso8601String().substring(0, 10);
  }
  int get _dailyChallengeType => DateTime.now().difference(DateTime(2026, 1, 1)).inDays % 3;
  int get _dailyChallengeTarget => _dailyChallengeType == 0 ? 5 : 3;
  String get _dailyChallengeTitle => switch (_dailyChallengeType) {
    0 => 'چالش روزانه: پنج بار تغییر مسیر',
    1 => 'چالش روزانه: سه بار نیترو',
    _ => 'چالش روزانه: سه بار دریفت',
  };
  String get _dailyChallengeAction => ['lane', 'nitro', 'drift'][_dailyChallengeType];
  bool _isCarUnlocked(int index) => _driverLevel >= _carUnlockLevels[index];
  static const _weatherOptions = ['آفتابی', 'بارانی', 'مه‌آلود'];

  int get _missionType => widget.stage % 3;
  int get _missionTarget => _missionType == 0 ? 3 : 2;
  String get _missionTitle => switch (_missionType) {
    0 => 'مأموریت: سه بار تغییر مسیر بده',
    1 => 'مأموریت: دو بار نیترو فعال کن',
    _ => 'مأموریت: دو بار دریفت انجام بده',
  };
  String get _missionAction => switch (_missionType) {
    0 => 'lane',
    1 => 'nitro',
    _ => 'drift',
  };

  int get _carSpeedBonus => _carIndex == 2 ? 2 : 0;
  int get _carDriftBonus => _carIndex == 1 ? 2 : 0;
  int get _weatherSpeedPenalty => _weather == 'بارانی' ? 1 : _weather == 'مه‌آلود' ? 2 : 0;

  String get _weatherEffect => switch (_weather) {
    'بارانی' => 'باران: کاهش ۱ امتیاز سرعت در هر ثانیه؛ نیترو این اثر را خنثی می‌کند.',
    'مه‌آلود' => 'مه: کاهش ۲ امتیاز سرعت در هر ثانیه؛ نیترو این اثر را خنثی می‌کند.',
    _ => 'هوای آفتابی: بدون جریمه سرعت.',
  };

  String get _carProfile => switch (_carIndex) {
    1 => 'فرمان‌پذیری بهتر • امتیاز دریفت بیشتر',
    2 => 'شتاب بالاتر • امتیاز سرعت بیشتر',
    _ => 'خودروی متعادل • عملکرد استاندارد',
  };

  @override
  void initState() {
    super.initState();
    _weather = _weatherOptions[(widget.stage - 1) % _weatherOptions.length];
    _loadAchievements();
  }

  Future<void> _loadAchievements() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final previousPeriod = prefs.getString('speed_race_season_period_v1') ?? '';
    final previousRaces = prefs.getInt('speed_race_season_races_v1') ?? 0;
    final previousPoints = prefs.getInt('speed_race_season_points_v1') ?? 0;
    final previousWins = prefs.getInt('speed_race_season_wins_v1') ?? 0;
    final seasonHistory = prefs.getStringList('speed_race_season_history_v1') ?? <String>[];
    final weeklySkillHistory = prefs.getStringList('speed_race_weekly_skill_history_v1') ?? <String>[];
    final previousWeeklySkillPeriod = prefs.getString('speed_race_weekly_skill_period_v1') ?? '';
    var savedSkillStage = (prefs.getInt('speed_race_weekly_skill_stage_v1') ?? 1).clamp(1, 4).toInt();
    var savedSkillStreak = max(0, prefs.getInt('speed_race_weekly_skill_streak_v1') ?? 0);
    if (previousWeeklySkillPeriod.isNotEmpty && previousWeeklySkillPeriod != _weeklyKey) {
      final oldSpeed = prefs.getInt('speed_race_weekly_skill_speed_v1') ?? 0;
      final oldDrift = prefs.getInt('speed_race_weekly_skill_drift_v1') ?? 0;
      final oldControl = prefs.getInt('speed_race_weekly_skill_control_v1') ?? 0;
      final oldStage = savedSkillStage;
      final oldComplete = oldSpeed >= 1500 * oldStage && oldDrift >= 8 * oldStage && oldControl >= 6 * oldStage;
      final previousMonday = DateTime.tryParse(previousWeeklySkillPeriod);
      final currentMonday = DateTime.tryParse(_weeklyKey);
      final consecutiveWeek = previousMonday != null && currentMonday != null && currentMonday.difference(previousMonday).inDays == 7;
      savedSkillStreak = consecutiveWeek && oldComplete ? savedSkillStreak + 1 : 0;
      savedSkillStage = min(4, savedSkillStreak + 1);
      if (oldSpeed > 0 || oldDrift > 0 || oldControl > 0) {
        weeklySkillHistory.insert(0, '$previousWeeklySkillPeriod|$oldSpeed|$oldDrift|$oldControl|$oldStage|${oldComplete ? 1 : 0}');
        if (weeklySkillHistory.length > 8) weeklySkillHistory.removeRange(8, weeklySkillHistory.length);
        await prefs.setStringList('speed_race_weekly_skill_history_v1', weeklySkillHistory);
      }
      await prefs.setInt('speed_race_weekly_skill_stage_v1', savedSkillStage);
      await prefs.setInt('speed_race_weekly_skill_streak_v1', savedSkillStreak);
    }
    if (previousPeriod.isNotEmpty && previousPeriod != _seasonKey && previousRaces > 0) {
      final previousRank = previousPoints >= 12000 ? 'قهرمان' : previousPoints >= 8000 ? 'الماسی' : previousPoints >= 4000 ? 'طلایی' : previousPoints >= 1500 ? 'نقره‌ای' : 'برنزی';
      seasonHistory.insert(0, '$previousPeriod|$previousRaces|$previousPoints|$previousWins|$previousRank');
      if (seasonHistory.length > 12) seasonHistory.removeRange(12, seasonHistory.length);
      await prefs.setStringList('speed_race_season_history_v1', seasonHistory);
    }
    if (!mounted) return;
    setState(() {
      _seasonHistory = seasonHistory;
      _raceWins = prefs.getInt('speed_race_wins_v1') ?? 0;
      _seasonPeriodKey = previousPeriod;
      if (_seasonPeriodKey != _seasonKey) {
        _seasonPeriodKey = _seasonKey;
        _seasonRaces = 0;
        _seasonPoints = 0;
        _seasonWins = 0;
        _knockoutWins = 0;
        prefs.setString('speed_race_season_period_v1', _seasonPeriodKey);
        prefs.setInt('speed_race_season_races_v1', 0);
        prefs.setInt('speed_race_season_points_v1', 0);
        prefs.setInt('speed_race_season_wins_v1', 0);
        prefs.setInt('speed_race_knockout_wins_v1', 0);
      } else {
        _seasonRaces = prefs.getInt('speed_race_season_races_v1') ?? 0;
        _seasonPoints = prefs.getInt('speed_race_season_points_v1') ?? 0;
        _seasonWins = prefs.getInt('speed_race_season_wins_v1') ?? 0;
        _knockoutWins = prefs.getInt('speed_race_knockout_wins_v1') ?? 0;
      }
      _garageCredits = prefs.getInt('speed_race_garage_credits_v1') ?? 0;
      _driverXp = prefs.getInt('speed_race_driver_xp_v1') ?? 0;
      _dailyDateKey = prefs.getString('speed_race_daily_date_v1') ?? '';
      _weeklyPeriodKey = prefs.getString('speed_race_weekly_period_v1') ?? '';
      _weeklySkillHistory = weeklySkillHistory;
      _weeklySkillStage = savedSkillStage;
      _weeklySkillStreak = savedSkillStreak;
      final weeklySkillPeriod = prefs.getString('speed_race_weekly_skill_period_v1') ?? '';
      if (weeklySkillPeriod != _weeklyKey) {
        _weeklySkillSpeed = 0;
        _weeklySkillDrift = 0;
        _weeklySkillControl = 0;
        _weeklySkillRewardClaimed = false;
        prefs.setInt('speed_race_weekly_skill_speed_v1', 0);
        prefs.setInt('speed_race_weekly_skill_drift_v1', 0);
        prefs.setInt('speed_race_weekly_skill_control_v1', 0);
        prefs.setBool('speed_race_weekly_skill_reward_claimed_v1', false);
        prefs.setString('speed_race_weekly_skill_period_v1', _weeklyKey);
      } else {
        _weeklySkillSpeed = prefs.getInt('speed_race_weekly_skill_speed_v1') ?? 0;
        _weeklySkillDrift = prefs.getInt('speed_race_weekly_skill_drift_v1') ?? 0;
        _weeklySkillControl = prefs.getInt('speed_race_weekly_skill_control_v1') ?? 0;
        _weeklySkillRewardClaimed = prefs.getBool('speed_race_weekly_skill_reward_claimed_v1') ?? false;
      }
      if (_weeklyPeriodKey != _weeklyKey) {
        _weeklyPeriodKey = _weeklyKey;
        _weeklyRaceCount = 0;
        _weeklyCupPoints = 0;
        _weeklyRewardClaimed = false;
        prefs.setInt('speed_race_weekly_races_v1', 0);
        prefs.setInt('speed_race_weekly_points_v1', 0);
        prefs.setBool('speed_race_weekly_claimed_v1', false);
        prefs.setString('speed_race_weekly_period_v1', _weeklyPeriodKey);
      } else {
        _weeklyRaceCount = prefs.getInt('speed_race_weekly_races_v1') ?? 0;
        _weeklyCupPoints = prefs.getInt('speed_race_weekly_points_v1') ?? 0;
        _weeklyRewardClaimed = prefs.getBool('speed_race_weekly_claimed_v1') ?? false;
      }
      if (_dailyDateKey != _todayKey) {
        _dailyDateKey = _todayKey;
        _dailyProgress = 0;
        _dailyChallengeClaimed = false;
        _dailyLoginReward = 20;
        _garageCredits += _dailyLoginReward;
        _driverXp += 15;
        prefs.setInt('speed_race_garage_credits_v1', _garageCredits);
        prefs.setInt('speed_race_driver_xp_v1', _driverXp);
        prefs.setInt('speed_race_daily_progress_v1', 0);
        prefs.setBool('speed_race_daily_claimed_v1', false);
        prefs.setString('speed_race_daily_date_v1', _dailyDateKey);
      } else {
        _dailyProgress = prefs.getInt('speed_race_daily_progress_v1') ?? 0;
        _dailyChallengeClaimed = prefs.getBool('speed_race_daily_claimed_v1') ?? false;
      }
      final savedCar = prefs.getInt('speed_race_car_index_v1') ?? 0;
      _carIndex = savedCar >= 0 && savedCar < _cars.length && _driverLevel >= _carUnlockLevels[savedCar] ? savedCar : 0;
      _raceHistory = prefs.getStringList('speed_race_history_v1') ?? <String>[];
      _allTimeBestScore = prefs.getInt('speed_race_all_time_best_v1') ?? 0;
      _allTimeCarBestScores = List<int>.generate(3, (index) => prefs.getInt('speed_race_all_time_car_best_$index') ?? 0);
      _allTimeCarWins = List<int>.generate(3, (index) => prefs.getInt('speed_race_all_time_car_wins_$index') ?? 0);
      _allTimeCarRaceCounts = List<int>.generate(3, (index) => prefs.getInt('speed_race_all_time_car_races_$index') ?? 0);
      _allTimeCarScoreTotals = List<int>.generate(3, (index) => prefs.getInt('speed_race_all_time_car_score_total_$index') ?? 0);
      _allTimeBestAt = prefs.getString('speed_race_all_time_best_at_v1') ?? '';
      _allTimeCarBestAt = List<String>.generate(3, (index) => prefs.getString('speed_race_all_time_car_best_at_$index') ?? '');
      // Preserve older records and attach their original race date when available.
      for (final entry in _raceHistory) {
        final parts = entry.split('|');
        if (parts.length >= 7) {
          final score = int.tryParse(parts[2]) ?? 0;
          final car = int.tryParse(parts[6]) ?? -1;
          final racedAt = parts[0];
          if (score > _allTimeBestScore || (_allTimeBestScore > 0 && _allTimeBestAt.isEmpty && score == _allTimeBestScore)) {
            _allTimeBestScore = max(_allTimeBestScore, score);
            if (_allTimeBestAt.isEmpty) _allTimeBestAt = racedAt;
          }
          if (car >= 0 && car < _allTimeCarBestScores.length) {
            if (score > _allTimeCarBestScores[car] || (_allTimeCarBestScores[car] > 0 && _allTimeCarBestAt[car].isEmpty && score == _allTimeCarBestScores[car])) {
              _allTimeCarBestScores[car] = max(_allTimeCarBestScores[car], score);
              if (_allTimeCarBestAt[car].isEmpty) _allTimeCarBestAt[car] = racedAt;
            }
            if (!prefs.containsKey('speed_race_all_time_car_wins_${car}') && parts[4] == '1') {
              _allTimeCarWins[car]++;
            }
            if (!prefs.containsKey('speed_race_all_time_car_races_${car}')) {
              _allTimeCarRaceCounts[car]++;
              _allTimeCarScoreTotals[car] += score;
            }
          }
        }
      }
      prefs.setInt('speed_race_all_time_best_v1', _allTimeBestScore);
      prefs.setString('speed_race_all_time_best_at_v1', _allTimeBestAt);
      for (var index = 0; index < _cars.length; index++) {
        prefs.setInt('speed_race_all_time_car_best_$index', _allTimeCarBestScores[index]);
        prefs.setString('speed_race_all_time_car_best_at_$index', _allTimeCarBestAt[index]);
        prefs.setInt('speed_race_all_time_car_wins_$index', _allTimeCarWins[index]);
        prefs.setInt('speed_race_all_time_car_races_$index', _allTimeCarRaceCounts[index]);
        prefs.setInt('speed_race_all_time_car_score_total_$index', _allTimeCarScoreTotals[index]);
      }
            _unlockedAchievements = (prefs.getStringList('speed_race_achievements_v1') ?? <String>[]).toSet();
      _speedDrillBest = prefs.getInt('speed_race_drill_speed_best_v1') ?? 0;
      _driftDrillBest = prefs.getInt('speed_race_drill_drift_best_v1') ?? 0;
      _controlDrillBest = prefs.getInt('speed_race_drill_control_best_v1') ?? 0;
      _drillRankHistory = prefs.getStringList('speed_race_drill_rank_history_v1') ?? <String>[];
      _speedDrillProgress = _speedDrillBest;
      _driftDrillProgress = _driftDrillBest;
      _controlDrillProgress = _controlDrillBest;
    });
  }

  Future<void> _saveAchievements() async {
    final prefs = await SharedPreferences.getInstance();
    final wins = _raceWins + (_score > _rivalScore ? 1 : 0);
    final unlocked = Set<String>.from(_unlockedAchievements);
    if (wins >= 1) unlocked.add('first_win');
    if (wins >= 5) unlocked.add('five_wins');
    if (_missionChain >= 5) unlocked.add('mission_chain');
    if (_score >= 500) unlocked.add('speed_demon');
    if (_driftTicks >= 5) unlocked.add('drift_master');
    _weeklyRaceCount++;
    _weeklyCupPoints += max(0, _score);
    _weeklySkillSpeed += max(0, _score);
    _weeklySkillDrift += _raceDriftCount;
    _weeklySkillControl += _raceControlCount;
    final skillStageTarget = _weeklySkillStage;
    if (!_weeklySkillRewardClaimed && _weeklySkillSpeed >= 1500 * skillStageTarget && _weeklySkillDrift >= 8 * skillStageTarget && _weeklySkillControl >= 6 * skillStageTarget) {
      _weeklySkillRewardClaimed = true;
      final skillCredits = 60 * skillStageTarget;
      final skillXp = 50 * skillStageTarget;
      _garageCredits += skillCredits;
      _driverXp += skillXp;
      _message = 'مرحله $skillStageTarget چالش‌های مهارتی کامل شد؛ $skillCredits اعتبار و $skillXp XP دریافت کردی!';
    }
    _seasonRaces++;
    _seasonPoints += max(0, _score);
    final seasonWon = _score > _rivalScore;
    if (seasonWon) {
      _seasonWins++;
      _knockoutWins++;
      if (_knockoutWins >= 3) {
        _garageCredits += 120;
        _driverXp += 100;
        _knockoutWins = 0;
        _message = 'قهرمانی حذفی! ۱۲۰ اعتبار و ۱۰۰ XP دریافت کردی.';
      }
    } else {
      _knockoutWins = 0;
    }
    if (_weeklyRaceCount >= 3 && !_weeklyRewardClaimed) {
      _weeklyRewardClaimed = true;
      final rewardCredits = _weeklyCupPoints >= 1800 ? 180 : _weeklyCupPoints >= 1200 ? 140 : 100;
      final rewardXp = _weeklyCupPoints >= 1800 ? 140 : _weeklyCupPoints >= 1200 ? 110 : 80;
      _garageCredits += rewardCredits;
      _driverXp += rewardXp;
      _message = 'جام هفتگی تکمیل شد؛ $_weeklyCupPoints امتیاز و $rewardCredits اعتبار و $rewardXp XP جایزه گرفتی!';
    }
    if (_weeklyRewardClaimed) unlocked.add('weekly_champion');
    final won = _score > _rivalScore;
    final carIndex = _carIndex.clamp(0, _cars.length - 1);
    final recordTime = DateTime.now().toIso8601String();
    if (_score > _allTimeBestScore) {
      _allTimeBestScore = _score;
      _allTimeBestAt = recordTime;
    }
    if (_score > _allTimeCarBestScores[carIndex]) {
      _allTimeCarBestScores[carIndex] = _score;
      _allTimeCarBestAt[carIndex] = recordTime;
    }
    if (won) _allTimeCarWins[carIndex]++;
    _allTimeCarRaceCounts[carIndex]++;
    _allTimeCarScoreTotals[carIndex] += max(0, _score);
    final history = List<String>.from(_raceHistory);
    history.insert(0, '${DateTime.now().toIso8601String()}|${widget.stage}|$_score|$_rivalScore|${won ? 1 : 0}|$_weather|$_carIndex');
    if (history.length > 20) history.removeRange(20, history.length);
    await prefs.setInt('speed_race_drill_speed_best_v1', _speedDrillBest);
    await prefs.setInt('speed_race_drill_drift_best_v1', _driftDrillBest);
    await prefs.setInt('speed_race_drill_control_best_v1', _controlDrillBest);
    await prefs.setStringList('speed_race_drill_rank_history_v1', _drillRankHistory);
    await prefs.setInt('speed_race_wins_v1', wins);
    await prefs.setInt('speed_race_driver_xp_v1', _driverXp);
    await prefs.setInt('speed_race_garage_credits_v1', _garageCredits);
    await prefs.setInt('speed_race_daily_progress_v1', _dailyProgress);
    await prefs.setBool('speed_race_daily_claimed_v1', _dailyChallengeClaimed);
    await prefs.setString('speed_race_daily_date_v1', _dailyDateKey);
    await prefs.setInt('speed_race_season_races_v1', _seasonRaces);
    await prefs.setInt('speed_race_season_points_v1', _seasonPoints);
    await prefs.setInt('speed_race_season_wins_v1', _seasonWins);
    await prefs.setInt('speed_race_knockout_wins_v1', _knockoutWins);
    await prefs.setString('speed_race_season_period_v1', _seasonPeriodKey);
    await prefs.setInt('speed_race_weekly_races_v1', _weeklyRaceCount);
    await prefs.setInt('speed_race_weekly_points_v1', _weeklyCupPoints);
    await prefs.setBool('speed_race_weekly_claimed_v1', _weeklyRewardClaimed);
    await prefs.setString('speed_race_weekly_period_v1', _weeklyPeriodKey);
    await prefs.setInt('speed_race_weekly_skill_speed_v1', _weeklySkillSpeed);
    await prefs.setInt('speed_race_weekly_skill_drift_v1', _weeklySkillDrift);
    await prefs.setInt('speed_race_weekly_skill_control_v1', _weeklySkillControl);
    await prefs.setBool('speed_race_weekly_skill_reward_claimed_v1', _weeklySkillRewardClaimed);
    await prefs.setInt('speed_race_weekly_skill_stage_v1', _weeklySkillStage);
    await prefs.setInt('speed_race_weekly_skill_streak_v1', _weeklySkillStreak);
    await prefs.setString('speed_race_weekly_skill_period_v1', _weeklyKey);
    await prefs.setStringList('speed_race_weekly_skill_history_v1', _weeklySkillHistory);
    await prefs.setInt('speed_race_car_index_v1', _carIndex);
    await prefs.setStringList('speed_race_achievements_v1', unlocked.toList());
    await prefs.setStringList('speed_race_history_v1', history);
    await prefs.setInt('speed_race_all_time_best_v1', _allTimeBestScore);
    await prefs.setString('speed_race_all_time_best_at_v1', _allTimeBestAt);
    for (var index = 0; index < _cars.length; index++) {
      await prefs.setInt('speed_race_all_time_car_best_$index', _allTimeCarBestScores[index]);
      await prefs.setString('speed_race_all_time_car_best_at_$index', _allTimeCarBestAt[index]);
      await prefs.setInt('speed_race_all_time_car_wins_$index', _allTimeCarWins[index]);
      await prefs.setInt('speed_race_all_time_car_races_$index', _allTimeCarRaceCounts[index]);
      await prefs.setInt('speed_race_all_time_car_score_total_$index', _allTimeCarScoreTotals[index]);
    }
    if (!mounted) return;
    setState(() {
      _raceWins = wins;
      _raceHistory = history;
      _unlockedAchievements = unlocked;
    });
  }

  void _start() {
    _timer?.cancel();
    setState(() {
      _lane = 1;
      _trafficLane = _random.nextInt(3);
      _rivalLane = 2;
      _score = 0;
      _rivalScore = 0;
      _lastReward = 0;
      _lastXpReward = 0;
      _missionProgress = 0;
      _missionReward = 0;
      _missionClaimed = false;
      _seconds = 45;
      _nitro = 100;
      _policeHeat = 0;
      _driftTicks = 0;
      _raceDriftCount = 0;
      _raceControlCount = 0;
      _nitroActive = false;
      _collisionWarning = false;
      _running = true;
      _finished = false;
      _message = 'مسابقه شروع شد؛ مراقب ترافیک و خودروی پلیس باش!';
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_running) return;
      setState(() {
        final usingNitro = _nitroActive;
        _seconds--;
        _trafficLane = _random.nextInt(3);
        _advanceRival();
        final weatherPenalty = usingNitro ? 0 : _weatherSpeedPenalty;
        _score += max(1, (_nitroActive ? 5 : 2) + _engineLevel + _carSpeedBonus - weatherPenalty);
        if (_driftTicks > 0) {
          _score += 4 + _handlingLevel + _carDriftBonus;
          _driftTicks--;
        }
        _nitro = min(100, _nitro + 2);
        _policeHeat = min(100, _policeHeat + (widget.stage >= 4 ? 3 : 2));
        if (_nitroActive) {
          _policeHeat = max(0, _policeHeat - 7);
          _nitroActive = false;
        }
        if (_trafficLane == _lane && !usingNitro) {
          if (_collisionWarning) {
            _finish('با خودروی جلویی برخورد کردی؛ مسابقه تمام شد.');
          } else {
            _collisionWarning = true;
            _message = 'هشدار! خودرویی در مسیر توست؛ مسیرت را عوض کن.';
          }
        } else {
          _collisionWarning = false;
        }
        if (_running && _policeHeat >= 100) {
          _finish('پلیس به تو رسید؛ باید زودتر از نیترو و دریفت استفاده می‌کردی.');
        } else if (_running && _seconds <= 0) {
          _finish('خط پایان! مسابقه به پایان رسید.');
        }
      });
    });
  }

  void _finish(String reason) {
    if (!_running) return;
    _timer?.cancel();
    _running = false;
    _finished = true;
    _message = reason;
    if (!_missionClaimed && _missionProgress >= _missionTarget) {
      _missionClaimed = true;
      _missionChain = min(5, _missionChain + 1);
      _missionReward = 15 + widget.stage * 3 + (_missionChain - 1) * 5;
      _garageCredits += _missionReward;
    } else {
      _missionChain = 0;
    }
    final won = _score > _rivalScore;
    final previousSpeedRank = _drillRankLevel(_speedDrillBest, const [150, 300, 500, 700]);
    final previousDriftRank = _drillRankLevel(_driftDrillBest, const [2, 4, 5, 8]);
    final previousControlRank = _drillRankLevel(_controlDrillBest, const [1, 2, 3, 4]);
    _speedDrillProgress = max(_speedDrillProgress, _score);
    _driftDrillProgress = max(_driftDrillProgress, _driftTicks);
    _controlDrillProgress = max(_controlDrillProgress, _missionProgress);
    _speedDrillBest = max(_speedDrillBest, _speedDrillProgress);
    _driftDrillBest = max(_driftDrillBest, _driftDrillProgress);
    _controlDrillBest = max(_controlDrillBest, _controlDrillProgress);
    void recordRank(String skill, int previousRank, int currentRank, int best) {
      if (currentRank > previousRank) {
        _drillRankHistory.insert(0, '${DateTime.now().toIso8601String()}|$skill|$currentRank|$best');
      }
    }
    recordRank('سرعت', previousSpeedRank, _drillRankLevel(_speedDrillBest, const [150, 300, 500, 700]), _speedDrillBest);
    recordRank('دریفت', previousDriftRank, _drillRankLevel(_driftDrillBest, const [2, 4, 5, 8]), _driftDrillBest);
    recordRank('کنترل مسیر', previousControlRank, _drillRankLevel(_controlDrillBest, const [1, 2, 3, 4]), _controlDrillBest);
    if (_drillRankHistory.length > 30) {
      _drillRankHistory = _drillRankHistory.take(30).toList();
    }
    _coachGoalsCompleted = (won ? 1 : 0) +
        (_missionClaimed ? 1 : 0) +
        (_driftTicks >= 5 ? 1 : 0);
    if (_coachGoalsCompleted == 3) {
      _coachFeedback = 'عالی! هر سه هدف مربی را کامل کردی. همین ترکیب را در مسابقه بعدی تکرار کن.';
    } else if (!won) {
      _coachFeedback = 'هدف بعدی: برای عبور از رقیب، تغییر مسیر را زودتر انجام بده و نیترو را در مسیر باز نگه دار.';
    } else if (!_missionClaimed) {
      _coachFeedback = 'هدف بعدی: مأموریت مسابقه را کامل کن تا زنجیره موفقیت و پاداش بیشتری بگیری.';
    } else {
      _coachFeedback = 'هدف بعدی: پنج دریفت موفق ثبت کن تا کنترل خودرو و امتیاز مهارتی‌ات بهتر شود.';
    }
    if (won) {
      _lastReward = 25 + widget.stage * 5;
      _garageCredits += _lastReward;
      widget.onScore(_score ~/ 3 + 20);
    }
    final completedMission = _missionClaimed;
    _lastXpReward = max(10, _score ~/ 10) + (won ? 25 : 0) + (completedMission ? 15 : 0);
    _driverXp += _lastXpReward;
    unawaited(_saveAchievements());
  }

  void _advanceRival() {
    final difficulty = widget.stage.clamp(1, 4).toInt();
    if (_random.nextInt(5) < difficulty) {
      final nextLanes = [0, 1, 2].where((lane) => lane != _rivalLane).toList();
      _rivalLane = nextLanes[_random.nextInt(nextLanes.length)];
    }
    _rivalScore += 1 + difficulty;
  }

  void _recordDailyAction(String action) {
    if (_dailyChallengeClaimed || action != _dailyChallengeAction) return;
    _dailyProgress = min(_dailyChallengeTarget, _dailyProgress + 1);
    if (_dailyProgress >= _dailyChallengeTarget) {
      _dailyChallengeClaimed = true;
      _garageCredits += 30;
      _driverXp += 25;
      _message = 'چالش روزانه تکمیل شد؛ ۳۰ اعتبار و ۲۵ تجربه دریافت کردی!';
    }
    unawaited(_persistDailyProgress());
  }

  Future<void> _persistDailyProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('speed_race_garage_credits_v1', _garageCredits);
    await prefs.setInt('speed_race_driver_xp_v1', _driverXp);
    await prefs.setInt('speed_race_daily_progress_v1', _dailyProgress);
    await prefs.setBool('speed_race_daily_claimed_v1', _dailyChallengeClaimed);
    await prefs.setString('speed_race_daily_date_v1', _todayKey);
  }

  void _changeLane(int lane) {
    if (!_running || lane < 0 || lane > 2) return;
    setState(() {
      if (lane != _lane) {
        _raceControlCount++;
        if (_missionAction == 'lane') _missionProgress++;
        _recordDailyAction('lane');
      }
      _lane = lane;
      if (_collisionWarning) {
        _collisionWarning = false;
        _message = 'مسیر عوض شد؛ از مانع فاصله گرفتی.';
      }
    });
  }

  void _useNitro() {
    if (!_running || _nitro < 25) return;
    setState(() {
      if (_missionAction == 'nitro') _missionProgress++;
      _recordDailyAction('nitro');
      _nitro -= 25;
      _nitroActive = true;
      _message = 'نیترو فعال شد! از رقیب فاصله بگیر.';
    });
  }

  void _drift() {
    if (!_running) return;
    setState(() {
      if (_missionAction == 'drift') _missionProgress++;
      _raceDriftCount++;
      _recordDailyAction('drift');
      _driftTicks = 3;
      _policeHeat = max(0, _policeHeat - 12);
      _message = 'دریفت موفق؛ امتیاز اضافه و کاهش تعقیب پلیس!';
    });
  }

  void _openGarage() {
    if (_running) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF211A32),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, modalSetState) => Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('گاراژ و ارتقای خودرو', style: TextStyle(color: Color(0xFFFFC857), fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('اعتبار گاراژ: $_garageCredits'),
            Align(alignment: Alignment.centerRight, child: Text('سطح راننده: $_driverLevel • $_levelProgress/۱۰۰ XP', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 12))),
            DropdownButton<int>(
              value: _carIndex,
              isExpanded: true,
              items: List.generate(_cars.length, (i) => DropdownMenuItem(value: i, enabled: _isCarUnlocked(i), child: Text(_isCarUnlocked(i) ? _cars[i] : '${_cars[i]} • بازشدن در سطح ${_carUnlockLevels[i]}'))),
              onChanged: (v) {
                if (v == null || !_isCarUnlocked(v)) return;
                setState(() => _carIndex = v);
                modalSetState(() {});
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(_carProfile, style: const TextStyle(color: Color(0xFFFFC857), fontSize: 12)),
            ),
            ListTile(
              title: Text('تقویت موتور - سطح $_engineLevel از ۵'),
              subtitle: const Text('افزایش امتیاز سرعت در هر ثانیه مسابقه'),
              trailing: TextButton(
                onPressed: _garageCredits < 30 || _engineLevel >= 5 ? null : () {
                  setState(() { _garageCredits -= 30; _engineLevel++; });
                  modalSetState(() {});
                },
                child: Text(_engineLevel >= 5 ? 'حداکثر' : '۳۰ اعتبار'),
              ),
            ),
            ListTile(
              title: Text('فرمان‌پذیری - سطح $_handlingLevel از ۵'),
              subtitle: const Text('افزایش امتیاز دریفت و کنترل بهتر'),
              trailing: TextButton(
                onPressed: _garageCredits < 30 || _handlingLevel >= 5 ? null : () {
                  setState(() { _garageCredits -= 30; _handlingLevel++; });
                  modalSetState(() {});
                },
                child: Text(_handlingLevel >= 5 ? 'حداکثر' : '۳۰ اعتبار'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFFF4FA3);
    return Scaffold(
      backgroundColor: const Color(0xFF100B14),
      appBar: AppBar(
        elevation: 0,
        title: const Text('مسابقه سرعت', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: const Color(0xFF170F1B),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF3A1731), Color(0xFF170F1B)],
            ),
          ),
        ),
        actions: [IconButton(onPressed: _openGarage, icon: const Icon(Icons.garage_outlined), tooltip: 'گاراژ')],
      ),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(14), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _stat('امتیاز تو', '$_score'),
          _stat('رقیب رایانه‌ای', '$_rivalScore'),
          _stat('زمان', '$_seconds'),
        ]),
        const SizedBox(height: 9),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('پیشرفت مسابقه', style: TextStyle(color: Colors.white70, fontSize: 12)),
          Text('${((45 - _seconds) / 45 * 100).round()}٪', style: const TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 12)),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ((45 - _seconds) / 45).clamp(0.0, 1.0).toDouble(),
            minHeight: 7,
            backgroundColor: Colors.white12,
            color: accent,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: const Color(0xFF211522),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: BorderSide(color: accent.withValues(alpha: .22)),
          ),
          child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: Text('خودرو: ${_cars[_carIndex]}', maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Flexible(child: Text('آب‌وهوا: $_weather', textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: accent))),
          ]),
        )),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(_weatherEffect, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ),
        Card(
          color: const Color(0xFF211A32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              const Icon(Icons.flag_outlined, color: Color(0xFFFFC857)),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_missionTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('پیشرفت: ${_missionProgress.clamp(0, _missionTarget)} از $_missionTarget', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('زنجیره مأموریت‌های موفق: $_missionChain از ۵', style: const TextStyle(color: Color(0xFFFFC857), fontSize: 11)),
              ])),
              if (_missionClaimed) const Icon(Icons.check_circle, color: Colors.greenAccent),
            ]),
          ),
        ),
        Card(
          color: const Color(0xFF211522),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('آمار راننده', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text('مسابقات ثبت‌شده: ${_raceHistory.length}  •  پیروزی‌ها: $_raceWins', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              Text('بهترین امتیاز: ${_bestRaceScore()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              Text('میانگین امتیاز: ${_averageRaceScore()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              Text('درصد پیروزی: ${_winRate()}٪', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('سطح راننده: $_driverLevel', style: const TextStyle(color: Color(0xFFFF79B8), fontWeight: FontWeight.bold)),
                Text('$_levelProgress از ۱۰۰ XP', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              ]),
              const SizedBox(height: 5),
              ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _levelProgress / 100, minHeight: 8, backgroundColor: Colors.white12, color: const Color(0xFFFF79B8))),
              const Text('خودروها در سطح‌های ۱، ۳ و ۵ باز می‌شوند.', style: TextStyle(color: Colors.white54, fontSize: 10)),
              const SizedBox(height: 10),
              Text('جایزه ورود امروز: ${_dailyLoginReward > 0 ? '+${_dailyLoginReward} اعتبار و ۱۵ XP' : 'دریافت‌شده'}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
              const SizedBox(height: 6),
              Text(_dailyChallengeTitle, style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Row(children: [Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _dailyProgress / _dailyChallengeTarget, minHeight: 7, backgroundColor: Colors.white12, color: const Color(0xFFFF79B8)))), const SizedBox(width: 8), Text('$_dailyProgress/${_dailyChallengeTarget}', style: const TextStyle(color: Colors.white70, fontSize: 11))]),
              Text(_dailyChallengeClaimed ? 'چالش امروز تکمیل شد • پاداش ۳۰ اعتبار و ۲۵ XP دریافت شد.' : 'پاداش تکمیل: ۳۰ اعتبار + ۲۵ XP', style: const TextStyle(color: Colors.white54, fontSize: 10)),
              const SizedBox(height: 10),
              const Text('رویداد ویژه هفتگی', style: TextStyle(color: Color(0xFFFFC857), fontSize: 12, fontWeight: FontWeight.bold)),
              const Text('سه مسابقه را در این هفته کامل کن.', style: TextStyle(color: Colors.white70, fontSize: 11)),
              const SizedBox(height: 4),
              Row(children: [Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (_weeklyRaceCount / 3).clamp(0.0, 1.0), minHeight: 7, backgroundColor: Colors.white12, color: const Color(0xFFFFC857)))), const SizedBox(width: 8), Text('${_weeklyRaceCount.clamp(0, 3)}/۳', style: const TextStyle(color: Colors.white70, fontSize: 11))]),
              Text('امتیاز جام این هفته: $_weeklyCupPoints • رتبه: ${_weeklyCupPoints >= 1800 ? 'طلایی' : _weeklyCupPoints >= 1200 ? 'نقره‌ای' : 'برنزی'}', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 11)),
              Text(_weeklyRewardClaimed ? 'جایزه جام دریافت شد.' : 'جوایز پس از سه مسابقه: برنزی ۱۰۰/۸۰ XP • نقره‌ای ۱۴۰/۱۱۰ XP • طلایی ۱۸۰/۱۴۰ XP (اعتبار/XP)', style: const TextStyle(color: Colors.white54, fontSize: 10)),
              const SizedBox(height: 8),
              const Text('جدول فصل ماهانه', style: TextStyle(color: Color(0xFFFFC857), fontSize: 12, fontWeight: FontWeight.bold)),
              Text('فصل $_seasonPeriodKey • رتبه: $_seasonRank', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_leagueName, style: const TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold, fontSize: 12)),
                Text(_leagueTier == 5 ? 'بالاترین لیگ' : 'تا صعود: ${max(0, _nextLeagueTarget - _seasonPoints)} امتیاز', style: const TextStyle(color: Colors.white60, fontSize: 10)),
              ]),
              const SizedBox(height: 5),
              ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _leagueProgress, minHeight: 8, backgroundColor: Colors.white12, color: const Color(0xFFFFC857))),
              Text('حریف مرحله: $_stageRivalTitle • مرحله ${widget.stage}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
              Text('مسیر لیگ: برنزی ← نقره‌ای ← طلایی ← الماسی ← قهرمانان', style: const TextStyle(color: Colors.white54, fontSize: 10)),
              Text('امتیاز فصل: $_seasonPoints • مسابقات: $_seasonRaces • پیروزی‌ها: $_seasonWins', style: const TextStyle(color: Colors.white70, fontSize: 11)),
              Text('مسیر حذفی: $_knockoutWins از ۳ پیروزی متوالی تا فینال', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(height: 8),
              const Text('عملکرد به تفکیک خودرو', style: TextStyle(color: Color(0xFFFFC857), fontSize: 12, fontWeight: FontWeight.bold)),
              ...List.generate(_cars.length, (index) => _carPerformanceRow(index)),
              const SizedBox(height: 12),
              const Text('روند امتیاز مسابقات اخیر', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              _recentPerformanceChart(),
              const SizedBox(height: 10),
              const Text('روند امتیاز اخیر به تفکیک خودرو', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              _recentCarPerformanceChart(),
              const SizedBox(height: 9),
              _driverPerformanceInsights(),
              const SizedBox(height: 9),
              _trainingDrillsCard(),
              const SizedBox(height: 9),
              _skillComparisonDashboard(),
              const SizedBox(height: 9),
              _weeklySkillChallengeCard(),
              const SizedBox(height: 8),
              const Text('جدول رکوردهای برتر', style: TextStyle(color: Color(0xFFFF79B8), fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              _localLeaderboard(),
              const SizedBox(height: 8),
              const Text('تاریخچه اخیر', style: TextStyle(fontWeight: FontWeight.bold)),
              if (_raceHistory.isEmpty) const Text('هنوز مسابقه‌ای ثبت نشده است.', style: TextStyle(color: Colors.white54, fontSize: 11)),
              ..._raceHistory.take(3).map((entry) {
                final parts = entry.split('|');
                if (parts.length < 6) return const SizedBox.shrink();
                return Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('مرحله ${parts[1]} • ${parts[2]} - ${parts[3]} • ${parts[4] == '1' ? 'برد' : 'عدم پیروزی'} • ${parts[5]}', style: const TextStyle(color: Colors.white70, fontSize: 11)));
              }),
            ]),
          ),
        ),
        Card(
          color: const Color(0xFF211522),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('دستاوردهای دائمی', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('تعداد پیروزی‌ها: $_raceWins', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: _showHallOfFame, icon: const Icon(Icons.emoji_events, color: Color(0xFFFFC857)), label: const Text('ورود به تالار افتخارات', style: TextStyle(color: Color(0xFFFFC857))), style: OutlinedButton.styleFrom(side: BorderSide(color: const Color(0xFFFFC857).withValues(alpha: .5)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
              _achievementRow('first_win', 'اولین پیروزی'),
              _achievementRow('five_wins', 'پنج پیروزی'),
              _achievementRow('mission_chain', 'زنجیره پنج مأموریت'),
              _achievementRow('speed_demon', 'سلطان سرعت • امتیاز ۵۰۰'),
              _achievementRow('drift_master', 'استاد دریفت • پنج دریفت'),
              _achievementRow('weekly_champion', 'قهرمان رویداد هفتگی'),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _weather == 'بارانی'
                ? [const Color(0xFF263B4A), const Color(0xFF101820)]
                : _weather == 'مه‌آلود'
                  ? [const Color(0xFF59616A), const Color(0xFF252A30)]
                  : [const Color(0xFF35465A), const Color(0xFF171B28)],
            ),
            border: Border.all(color: accent.withValues(alpha:.82), width: 1.6),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha:.3), blurRadius:22, offset:const Offset(0,10)),
              BoxShadow(color: accent.withValues(alpha:.10), blurRadius:16),
            ],
          ),
          child: Stack(children: [
            Row(children: List.generate(3, (i) => Expanded(child: Container(
              decoration: BoxDecoration(border: Border(
                left: BorderSide(color: Colors.white24, width: i == 2 ? 0 : 2),
              )),
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const SizedBox(height: 12),
                if (_trafficLane == i) const Icon(Icons.directions_car, color: Colors.orangeAccent, size: 38),
                if (_rivalLane == i) const Icon(Icons.directions_car_filled, color: Colors.lightBlueAccent, size: 32),
                const Spacer(),
                if (_lane == i) Icon(Icons.directions_car_filled, color: accent, size: 52),
                const SizedBox(height: 12),
              ]),
            )))),
            if (_weather == 'بارانی')
              const Positioned(top: 8, right: 12, child: Icon(Icons.grain, color: Colors.white54, size: 25)),
            if (_weather == 'مه‌آلود')
              const Positioned(top: 8, left: 12, child: Icon(Icons.cloud, color: Colors.white54, size: 25)),
          ]),
        ),
        const SizedBox(height: 10),
        _meter('نیترو', _nitro / 100, accent),
        _meter('تعقیب پلیس', _policeHeat / 100, Colors.redAccent),
        const SizedBox(height: 10),
        const Text('برای تغییر مسیر، خط دلخواه را انتخاب کن.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
        Row(children: List.generate(3, (i) => Expanded(child: Padding(
          padding: const EdgeInsets.all(4),
          child: FilledButton(
            onPressed: _running ? () => _changeLane(i) : null,
            style: FilledButton.styleFrom(backgroundColor: _lane == i ? accent : const Color(0xFF49345F), foregroundColor: Colors.black),
            child: Text('مسیر ${i + 1}'),
          ),
        )))),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _running ? _useNitro : null, icon: const Icon(Icons.bolt), label: const Text('نیترو'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _running ? _drift : null, icon: const Icon(Icons.rotate_right), label: const Text('دریفت'))),
        ]),
        const SizedBox(height: 8),
        Text(_message, textAlign: TextAlign.center, style: TextStyle(color: accent)),
        const SizedBox(height: 10),
        if (!_running) ...[
          if (_finished) Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF211522),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: .35)),
            ),
            child: Column(children: [
              Text(
                _score > _rivalScore ? 'پیروزی در مسابقه!' : _score == _rivalScore ? 'مسابقه مساوی شد!' : 'این مسابقه را واگذار کردی',
                style: TextStyle(color: accent, fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 7),
              Text('اختلاف امتیاز: ${(_score - _rivalScore).abs()}'),
              const SizedBox(height: 4),
              Text(_lastReward > 0 ? 'پاداش برد: $_lastReward اعتبار' : 'پاداش برد دریافت نشد.'),
              Text(_missionReward > 0 ? 'پاداش مأموریت: $_missionReward اعتبار' : 'پاداش مأموریت: دریافت نشد.'),
              Text('زنجیره موفق فعلی: $_missionChain از ۵ مأموریت'),
              Text('تجربه این مسابقه: +$_lastXpReward XP • سطح راننده: $_driverLevel'),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFF171018),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFF79B8).withValues(alpha: .35)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Row(children: [
                    Icon(Icons.school, color: Color(0xFFFFC857), size: 17),
                    SizedBox(width: 6),
                    Text('بازخورد مربی رانندگی', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold, fontSize: 11)),
                  ]),
                  const SizedBox(height: 6),
                  Text('اهداف تکمیل‌شده: $_coachGoalsCompleted از ۳', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _coachGoalsCompleted / 3,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      color: const Color(0xFFFF79B8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(_coachFeedback, style: const TextStyle(color: Colors.white70, fontSize: 10)),
                  const SizedBox(height: 4),
                  const Text('اهداف: پیروزی • تکمیل مأموریت • پنج دریفت موفق', style: TextStyle(color: Colors.white38, fontSize: 9)),
                ]),
              ),
              Text('موجودی گاراژ: $_garageCredits اعتبار', style: const TextStyle(color: Colors.white70)),
            ]),
          ),
          FilledButton.icon(key: const ValueKey('startRaceButton'), onPressed: _start, icon: const Icon(Icons.flag), label: Text(_finished ? 'مسابقه دوباره' : 'شروع مسابقه')),
          OutlinedButton.icon(onPressed: _openGarage, icon: const Icon(Icons.garage), label: const Text('ورود به گاراژ')),
        ],
      ])),
    );
  }

  Widget _recentPerformanceChart() {
    final recent = _raceHistory.reversed.take(5).toList().reversed.toList();
    final scores = recent.map((entry) {
      final parts = entry.split('|');
      return parts.length >= 3 ? (int.tryParse(parts[2]) ?? 0) : 0;
    }).toList();
    if (scores.isEmpty) {
      return const Text('پس از ثبت مسابقات، نمودار عملکرد نمایش داده می‌شود.', style: TextStyle(color: Colors.white54, fontSize: 11));
    }
    final maxScore = max(1, scores.reduce(max));
    return SizedBox(
      height: 112,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(scores.length, (index) {
          final score = scores[index];
          final parts = recent[index].split('|');
          final stage = parts.length >= 2 ? parts[1] : '?';
          final barHeight = 12.0 + (score / maxScore) * 58.0;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('$score', style: const TextStyle(color: Colors.white70, fontSize: 9)),
                  const SizedBox(height: 3),
                  Container(
                    height: barHeight,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF79B8), Color(0xFFB52D78)]),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('م$stage', style: const TextStyle(color: Colors.white54, fontSize: 9)),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _recentCarPerformanceChart() {
    final rows = <Widget>[];
    for (var carIndex = 0; carIndex < _cars.length; carIndex++) {
      final recent = _raceHistory.where((entry) {
        final parts = entry.split('|');
        return parts.length >= 7 && int.tryParse(parts[6]) == carIndex;
      }).take(4).toList().reversed.toList();
      if (recent.isEmpty) {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(_cars[carIndex], style: const TextStyle(color: Colors.white70, fontSize: 10))),
            const Text('هنوز مسابقه‌ای ثبت نشده', style: TextStyle(color: Colors.white38, fontSize: 9)),
          ]),
        ));
        continue;
      }
      final scores = recent.map((entry) {
        final parts = entry.split('|');
        return int.tryParse(parts[2]) ?? 0;
      }).toList();
      final maxScore = max(1, scores.reduce(max));
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_cars[carIndex], style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          SizedBox(
            height: 66,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(scores.length, (index) {
                final score = scores[index];
                final parts = recent[index].split('|');
                final stage = parts.length >= 2 ? parts[1] : '?';
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('$score', style: const TextStyle(color: Colors.white60, fontSize: 8)),
                        const SizedBox(height: 2),
                        Container(
                          height: 8.0 + (score / maxScore) * 34.0,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFFFC857), Color(0xFFB52D78)],
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text('م$stage', style: const TextStyle(color: Colors.white38, fontSize: 8)),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ]),
      ));
    }
    return Column(children: rows);
  }

  int _drillRankLevel(int best, List<int> thresholds) {
    var level = 0;
    for (final threshold in thresholds) {
      if (best >= threshold) level++;
    }
    return level;
  }

  String _drillRank(int best, List<int> thresholds) {
    if (best >= thresholds[3]) return 'الماس';
    if (best >= thresholds[2]) return 'طلا';
    if (best >= thresholds[1]) return 'نقره';
    if (best >= thresholds[0]) return 'برنز';
    return 'در انتظار آزمون';
  }

  Widget _weeklySkillChallengeCard() {
    final stage = _weeklySkillStage.clamp(1, 4).toInt();
    final goals = <Map<String, Object>>[
      {'name': 'سرعت', 'value': _weeklySkillSpeed, 'target': 1500 * stage, 'icon': Icons.speed},
      {'name': 'دریفت', 'value': _weeklySkillDrift, 'target': 8 * stage, 'icon': Icons.rotate_right},
      {'name': 'کنترل مسیر', 'value': _weeklySkillControl, 'target': 6 * stage, 'icon': Icons.alt_route},
    ];
    final complete = goals.every((goal) => (goal['value'] as int) >= (goal['target'] as int));
    Widget goalRow(Map<String, Object> goal) {
      final value = goal['value'] as int;
      final target = goal['target'] as int;
      final ratio = (value / target).clamp(0.0, 1.0).toDouble();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(goal['icon'] as IconData, color: const Color(0xFFFF79B8), size: 15),
            const SizedBox(width: 6),
            Expanded(child: Text(goal['name'] as String, style: const TextStyle(color: Colors.white70, fontSize: 10))),
            Text('$value / $target', style: const TextStyle(color: Colors.white60, fontSize: 9)),
            const SizedBox(width: 5),
            if (value >= target) const Icon(Icons.check_circle, color: Colors.greenAccent, size: 13),
          ]),
          const SizedBox(height: 3),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: ratio, minHeight: 5, backgroundColor: Colors.white12, color: const Color(0xFFFF79B8))),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF171018),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFFF79B8).withValues(alpha: .3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.event_available, color: Color(0xFFFFC857), size: 17),
          SizedBox(width: 6),
          Text('چالش‌های مهارتی هفتگی', style: TextStyle(color: Color(0xFFFFC857), fontSize: 11, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('مسیر چهارمرحله‌ای • مرحله $stage از ۴ • هفته منتهی به $_weeklyKey', style: const TextStyle(color: Colors.white38, fontSize: 8)),
        Text('تکمیل‌های هفتگی متوالی: $_weeklySkillStreak', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 8)),
        const SizedBox(height: 5),
        ...goals.map(goalRow),
        const SizedBox(height: 5),
        Text(
          _weeklySkillRewardClaimed
              ? 'مرحله $stage تکمیل شد • جایزه ${60 * stage} اعتبار و ${50 * stage} XP دریافت شده است.'
              : complete
                  ? 'هر سه هدف تکمیل شده‌اند؛ جایزه پس از ثبت مسابقه ذخیره می‌شود.'
                  : 'با جمع‌کردن امتیاز مسابقه، دریفت‌های موفق و پیشرفت مأموریت، هر سه هدف را کامل کن.',
          style: TextStyle(color: _weeklySkillRewardClaimed ? Colors.greenAccent : Colors.white54, fontSize: 9),
        ),
        const Divider(color: Colors.white12, height: 14),
        const Text('آرشیو هفته‌های گذشته', style: TextStyle(color: Color(0xFFFFC857), fontSize: 9, fontWeight: FontWeight.bold)),
        if (_weeklySkillHistory.isEmpty)
          const Text('پس از پایان اولین هفته دارای فعالیت، نتیجه آن اینجا ثبت می‌شود.', style: TextStyle(color: Colors.white38, fontSize: 8))
        else
          ..._weeklySkillHistory.take(4).map((entry) {
            final parts = entry.split('|');
            if (parts.length < 4) return const SizedBox.shrink();
            final archivedStage = parts.length > 4 ? parts[4] : '۱';
            final archivedComplete = parts.length > 5 && parts[5] == '1';
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${parts[0]} • مرحله $archivedStage • سرعت ${parts[1]} • دریفت ${parts[2]} • کنترل ${parts[3]} • ${archivedComplete ? 'تکمیل' : 'ناتمام'}',
                style: const TextStyle(color: Colors.white54, fontSize: 8),
              ),
            );
          }),
      ]),
    );
  }

  Widget _skillComparisonDashboard() {
    final skills = <Map<String, Object>>[
      {'name': 'سرعت', 'best': _speedDrillBest, 'target': 700, 'icon': Icons.speed, 'advice': 'در مسیرهای باز، زمان‌بندی نیترو را تمرین کن و تلاش کن رکورد امتیازت را در چند مسابقه بهتر کنی.'},
      {'name': 'دریفت', 'best': _driftDrillBest, 'target': 8, 'icon': Icons.rotate_right, 'advice': 'روی زمان‌بندی ورود و خروج از دریفت تمرکز کن و ابتدا دو دریفت موفق را هدف بگیر.'},
      {'name': 'کنترل مسیر', 'best': _controlDrillBest, 'target': 4, 'icon': Icons.alt_route, 'advice': 'تغییر مسیرها را زودتر برنامه‌ریزی کن و مأموریت مسابقه را بدون عجله دنبال کن.'},
    ];
    final scored = skills.map((skill) {
      final best = skill['best'] as int;
      final target = skill['target'] as int;
      return <String, Object>{
        ...skill,
        'ratio': (best / target).clamp(0.0, 1.0).toDouble(),
      };
    }).toList();
    scored.sort((a, b) => (b['ratio'] as double).compareTo(a['ratio'] as double));
    final strongest = scored.first;
    final weakest = scored.last;
    final hasProgress = (strongest['best'] as int) > 0;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF171018),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFFFC857).withValues(alpha: .25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.analytics_outlined, color: Color(0xFFFFC857), size: 17),
          SizedBox(width: 6),
          Text('مقایسه مهارت‌های راننده', style: TextStyle(color: Color(0xFFFFC857), fontSize: 11, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 8),
        ...scored.map((skill) {
          final ratio = skill['ratio'] as double;
          final best = skill['best'] as int;
          final target = skill['target'] as int;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(skill['icon'] as IconData, color: const Color(0xFFFF79B8), size: 15),
                const SizedBox(width: 6),
                Expanded(child: Text(skill['name'] as String, style: const TextStyle(color: Colors.white70, fontSize: 10))),
                Text('$best / $target', style: const TextStyle(color: Colors.white54, fontSize: 9)),
                const SizedBox(width: 6),
                Text('${(ratio * 100).round()}%', style: const TextStyle(color: Color(0xFFFFC857), fontSize: 9, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 3),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(value: ratio, minHeight: 6, backgroundColor: Colors.white12, color: const Color(0xFFFF79B8)),
              ),
            ]),
          );
        }),
        const SizedBox(height: 5),
        if (hasProgress)
          Text('نقطه قوت: ${strongest['name']} • اولویت تمرین: ${weakest['name']}', style: const TextStyle(color: Colors.white70, fontSize: 9))
        else
          const Text('پس از ثبت اولین مسابقه، مقایسه مهارت‌ها و پیشنهاد تمرین نمایش داده می‌شود.', style: TextStyle(color: Colors.white54, fontSize: 9)),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: const Color(0xFF241723),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFF79B8).withValues(alpha: .3)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.lightbulb_outline, color: Color(0xFFFFC857), size: 16),
            const SizedBox(width: 7),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('پیشنهاد تمرین هوشمند', style: TextStyle(color: Color(0xFFFFC857), fontSize: 9, fontWeight: FontWeight.bold)),
              const SizedBox(height: 3),
              Text(
                hasProgress
                    ? '${weakest['name']}: ${weakest['advice']}'
                    : 'برای شروع، یک مسابقه انجام بده تا بر اساس رکوردهای واقعی‌ات تمرین مناسب پیشنهاد شود.',
                style: const TextStyle(color: Colors.white70, fontSize: 9),
              ),
            ])),
          ]),
        ),
        const SizedBox(height: 3),
        const Text('درصدها نسبت به هدف نهایی هر مهارت محاسبه شده‌اند و رتبه‌بندی بازیکنان نیستند.', style: TextStyle(color: Colors.white38, fontSize: 8)),
      ]),
    );
  }

  Widget _trainingDrillsCard() {
    Widget drill(String title, String detail, int progress, int best, int target, IconData icon) {
      final ratio = (progress / target).clamp(0.0, 1.0).toDouble();
      final rankThresholds = title == 'تمرین سرعت'
          ? const [150, 300, 500, 700]
          : title == 'تمرین دریفت'
              ? const [2, 4, 5, 8]
              : const [1, 2, 3, 4];
      final rank = _drillRank(best, rankThresholds);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: const Color(0xFFFF79B8), size: 16),
            const SizedBox(width: 6),
            Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
            Text(rank, style: const TextStyle(color: Color(0xFFFFC857), fontSize: 9, fontWeight: FontWeight.bold)),
            const SizedBox(width: 6),
            Text('$progress / $target', style: const TextStyle(color: Color(0xFFFFC857), fontSize: 9)),
          ]),
          const SizedBox(height: 3),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: ratio, minHeight: 5, backgroundColor: Colors.white12, color: const Color(0xFFFF79B8))),
          const SizedBox(height: 2),
          Text('$detail • بهترین نتیجه: $best', style: const TextStyle(color: Colors.white54, fontSize: 9)),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: const Color(0xFF211522), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFFF79B8).withValues(alpha: .25))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.school, color: Color(0xFFFFC857), size: 17),
          SizedBox(width: 6),
          Text('برنامه تمرینی راننده', style: TextStyle(color: Color(0xFFFFC857), fontSize: 11, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 5),
        drill('تمرین سرعت', 'هدف: امتیاز مسابقه', _speedDrillProgress, _speedDrillBest, 500, Icons.speed),
        drill('تمرین دریفت', 'هدف: دریفت‌های موفق', _driftDrillProgress, _driftDrillBest, 5, Icons.rotate_right),
        drill('تمرین کنترل مسیر', 'هدف: پیشرفت مأموریت', _controlDrillProgress, _controlDrillBest, _missionTarget, Icons.alt_route),
        const Text('درجه‌بندی هر مهارت: برنز، نقره، طلا و الماس؛ رتبه بر اساس بهترین رکورد واقعی همان مهارت تعیین می‌شود.', style: TextStyle(color: Colors.white38, fontSize: 9)),
        const SizedBox(height: 3),
        const SizedBox(height: 8),
        const Divider(color: Colors.white12, height: 12),
        const Text('پرونده مهارت و ارتقای رتبه', style: TextStyle(color: Color(0xFFFFC857), fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        if (_drillRankHistory.isEmpty)
          const Text('هنوز ارتقای رتبه‌ای ثبت نشده است؛ با بهبود رکوردها مسیر پیشرفتت اینجا نمایش داده می‌شود.', style: TextStyle(color: Colors.white54, fontSize: 9))
        else
          ..._drillRankHistory.take(5).map((entry) {
            final parts = entry.split('|');
            if (parts.length < 4) return const SizedBox.shrink();
            final date = DateTime.tryParse(parts[0]);
            final dateLabel = date == null ? 'تاریخ نامشخص' : '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
            final rank = int.tryParse(parts[2]) ?? 0;
            final rankName = rank >= 4 ? 'الماس' : rank == 3 ? 'طلا' : rank == 2 ? 'نقره' : 'برنز';
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text('${parts[1]} • ارتقا به $rankName', style: const TextStyle(color: Colors.white70, fontSize: 9))),
                Text('$dateLabel • ${parts[3]}', style: const TextStyle(color: Colors.white38, fontSize: 8)),
              ]),
            );
          }),
        const Text('پیشرفت و بهترین نتیجه هر مهارت روی همین دستگاه نگهداری می‌شود.', style: TextStyle(color: Colors.white38, fontSize: 9)),
      ]),
    );
  }

  Widget _driverPerformanceInsights() {
    final recentScores = <int, List<int>>{};
    for (var carIndex = 0; carIndex < _cars.length; carIndex++) {
      final entries = _raceHistory.where((entry) {
        final parts = entry.split('|');
        return parts.length >= 7 && int.tryParse(parts[6]) == carIndex;
      }).take(4).toList().reversed;
      recentScores[carIndex] = entries.map((entry) {
        final parts = entry.split('|');
        return int.tryParse(parts[2]) ?? 0;
      }).toList();
    }

    final eligible = recentScores.entries.where((entry) => entry.value.isNotEmpty).toList();
    if (eligible.isEmpty) {
      return const Text('پس از ثبت مسابقه، تحلیل عملکرد و پیشنهاد تمرین نمایش داده می‌شود.', style: TextStyle(color: Colors.white54, fontSize: 10));
    }
    eligible.sort((a, b) {
      final aAverage = a.value.reduce((x, y) => x + y) / a.value.length;
      final bAverage = b.value.reduce((x, y) => x + y) / b.value.length;
      return bAverage.compareTo(aAverage);
    });
    final leader = eligible.first;
    final rows = <Widget>[];
    for (final entry in eligible) {
      final scores = entry.value;
      String trend = 'برای تشخیص روند، مسابقه بیشتری لازم است';
      Color trendColor = Colors.white54;
      IconData trendIcon = Icons.remove;
      if (scores.length >= 2) {
        final split = scores.length ~/ 2;
        final earlier = scores.take(split).reduce((a, b) => a + b) / split;
        final laterScores = scores.skip(split).toList();
        final later = laterScores.reduce((a, b) => a + b) / laterScores.length;
        final difference = later - earlier;
        if (difference > 0) {
          trend = 'روند رو به رشد • ' + difference.round().toString() + ' امتیاز بهتر';
          trendColor = Colors.greenAccent;
          trendIcon = Icons.trending_up;
        } else if (difference < 0) {
          trend = 'نیازمند تمرین • ' + difference.abs().round().toString() + ' امتیاز افت';
          trendColor = Colors.orangeAccent;
          trendIcon = Icons.trending_down;
        } else {
          trend = 'عملکرد باثبات';
          trendColor = Colors.lightBlueAccent;
          trendIcon = Icons.trending_flat;
        }
      }
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(_cars[entry.key], style: const TextStyle(color: Colors.white70, fontSize: 10))),
          Icon(trendIcon, color: trendColor, size: 15),
          const SizedBox(width: 4),
          Flexible(child: Text(trend, textAlign: TextAlign.end, style: TextStyle(color: trendColor, fontSize: 9))),
        ]),
      ));
    }
    final recommendedCar = _cars[leader.key];
    final scoresForLeader = leader.value;
    final trainingTip = scoresForLeader.length < 2
        ? 'برای ارزیابی دقیق‌تر، با خودروهای مختلف چند مسابقه ثبت کن.'
        : scoresForLeader.last < scoresForLeader.first
            ? 'تمرین تغییر مسیر و استفاده به‌موقع از نیترو را با خودروی ' + recommendedCar + ' ادامه بده.'
            : 'برای بهبود رکورد، زمان‌بندی دریفت و مدیریت نیترو را با خودروی ' + recommendedCar + ' تمرین کن.';
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF211522),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFFF79B8).withValues(alpha: .25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.insights, color: Color(0xFFFFC857), size: 17),
          const SizedBox(width: 6),
          const Expanded(child: Text('تحلیل عملکرد راننده', style: TextStyle(color: Color(0xFFFFC857), fontSize: 11, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 5),
        Text('بهترین میانگین در سوابق اخیر: ' + recommendedCar, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
        ...rows,
        const SizedBox(height: 5),
        Text('پیشنهاد تمرین: ' + trainingTip, style: const TextStyle(color: Colors.white60, fontSize: 10)),
        const SizedBox(height: 3),
        const Text('این تحلیل بر پایه حداکثر چهار مسابقه اخیر ثبت‌شده برای هر خودرو است.', style: TextStyle(color: Colors.white38, fontSize: 9)),
      ]),
    );
  }

  Widget _localLeaderboard() {
    final records = <List<String>>[];
    for (final entry in _raceHistory) {
      final parts = entry.split('|');
      if (parts.length < 6 || int.tryParse(parts[2]) == null) continue;
      records.add(parts);
    }
    records.sort((a, b) => (int.tryParse(b[2]) ?? 0).compareTo(int.tryParse(a[2]) ?? 0));
    final topRecords = records.take(5).toList();
    if (topRecords.isEmpty) {
      return const Text('هنوز رکوردی برای رتبه‌بندی ثبت نشده است.', style: TextStyle(color: Colors.white54, fontSize: 11));
    }
    return Column(
      children: List.generate(topRecords.length, (index) {
        final parts = topRecords[index];
        final carIndex = parts.length >= 7 ? int.tryParse(parts[6]) : null;
        final carName = carIndex != null && carIndex >= 0 && carIndex < _cars.length
            ? _cars[carIndex]
            : 'خودروی ثبت‌شده قدیمی';
        final score = int.tryParse(parts[2]) ?? 0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            SizedBox(width: 24, child: Text('${index + 1}.', style: TextStyle(color: index == 0 ? const Color(0xFFFFD166) : Colors.white54, fontWeight: FontWeight.bold))),
            Expanded(child: Text('$carName • مرحله ${parts[1]}', style: const TextStyle(color: Colors.white70, fontSize: 11))),
            Text('$score امتیاز', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 11, fontWeight: FontWeight.bold)),
          ]),
        );
      }),
    );
  }

  int _averageRaceScore() {
    if (_raceHistory.isEmpty) return 0;
    var total = 0;
    var count = 0;
    for (final entry in _raceHistory) {
      final parts = entry.split('|');
      if (parts.length < 3) continue;
      total += int.tryParse(parts[2]) ?? 0;
      count++;
    }
    return count == 0 ? 0 : (total / count).round();
  }

  int _winRate() {
    var wins = 0;
    var count = 0;
    for (final entry in _raceHistory) {
      final parts = entry.split('|');
      if (parts.length < 5) continue;
      if (parts[4] == '1') wins++;
      count++;
    }
    return count == 0 ? 0 : (wins * 100 / count).round();
  }

  Widget _carPerformanceRow(int carIndex) {
    var races = 0;
    var wins = 0;
    var scoreTotal = 0;
    for (final entry in _raceHistory) {
      final parts = entry.split('|');
      if (parts.length < 7 || int.tryParse(parts[6]) != carIndex) continue;
      races++;
      scoreTotal += int.tryParse(parts[2]) ?? 0;
      if (parts[4] == '1') wins++;
    }
    final average = races == 0 ? 0 : (scoreTotal / races).round();
    final rate = races == 0 ? 0 : (wins * 100 / races).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(_cars[carIndex], style: const TextStyle(color: Colors.white70, fontSize: 11))),
        Text('$races مسابقه • میانگین $average • برد $rate٪', style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ]),
    );
  }

  int _bestRaceScore() {
    var best = 0;
    for (final entry in _raceHistory) {
      final parts = entry.split('|');
      if (parts.length >= 3) best = max(best, int.tryParse(parts[2]) ?? 0);
    }
    return best;
  }

  int _bestScoreForCar(int carIndex) =>
      carIndex >= 0 && carIndex < _allTimeCarBestScores.length ? _allTimeCarBestScores[carIndex] : 0;

  int _winsForCar(int carIndex) =>
      carIndex >= 0 && carIndex < _allTimeCarWins.length ? _allTimeCarWins[carIndex] : 0;

  int _bestHistoricalScore() => _allTimeBestScore;

  double _averageScoreForCar(int index) =>
      index >= 0 && index < _allTimeCarRaceCounts.length && _allTimeCarRaceCounts[index] > 0
          ? _allTimeCarScoreTotals[index] / _allTimeCarRaceCounts[index]
          : 0;

  List<int> _rankedCarIndices() {
    final indices = List<int>.generate(_cars.length, (index) => index);
    indices.sort((a, b) {
      final aRaces = _allTimeCarRaceCounts[a];
      final bRaces = _allTimeCarRaceCounts[b];
      if (aRaces == 0 && bRaces > 0) return 1;
      if (bRaces == 0 && aRaces > 0) return -1;
      final averageOrder = _averageScoreForCar(b).compareTo(_averageScoreForCar(a));
      if (averageOrder != 0) return averageOrder;
      final winOrder = _winsForCar(b).compareTo(_winsForCar(a));
      if (winOrder != 0) return winOrder;
      final bestOrder = _bestScoreForCar(b).compareTo(_bestScoreForCar(a));
      if (bestOrder != 0) return bestOrder;
      return a.compareTo(b);
    });
    return indices;
  }

  Widget _carComparisonCard(int index, int rank) {
    final races = _allTimeCarRaceCounts[index];
    final average = _averageScoreForCar(index);
    final isLeader = rank == 1 && races > 0;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isLeader ? const Color(0xFF382A20) : const Color(0xFF241B25),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: isLeader
              ? const Color(0xFFFFC857).withValues(alpha: .75)
              : const Color(0xFFFF79B8).withValues(alpha: .24),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (isLeader) const Icon(Icons.emoji_events, color: Color(0xFFFFC857), size: 17),
          if (isLeader) const SizedBox(width: 5),
          Expanded(child: Text(_cars[index], style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))),
          Text(races == 0 ? 'بدون رتبه' : 'رتبه $rank', style: TextStyle(color: isLeader ? const Color(0xFFFFC857) : Colors.white54, fontWeight: FontWeight.bold, fontSize: 10)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Text('میانگین: ${races == 0 ? '—' : average.toStringAsFixed(1)}', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 10))),
          Expanded(child: Text('مسابقه: $races', style: const TextStyle(color: Colors.white60, fontSize: 10))),
          Expanded(child: Text('برد: ${_winsForCar(index)}', style: const TextStyle(color: Colors.white60, fontSize: 10))),
          Expanded(child: Text('بهترین: ${_bestScoreForCar(index)}', textAlign: TextAlign.end, style: const TextStyle(color: Colors.white60, fontSize: 10))),
        ]),
      ]),
    );
  }

  String _formatRecordDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return 'تاریخ ثبت موجود نیست';
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

    void _showHallOfFame() {
    final awards = <(String, String, String, IconData)>[
      ('first_win', 'اولین پیروزی', 'ثبت نخستین برد در مسابقه', Icons.flag),
      ('five_wins', 'پنج پیروزی', 'رسیدن به پنج برد ثبت‌شده', Icons.emoji_events),
      ('mission_chain', 'زنجیره مأموریت', 'تکمیل زنجیره پنج مأموریت', Icons.bolt),
      ('speed_demon', 'سلطان سرعت', 'کسب امتیاز ۵۰۰ در مسابقه', Icons.speed),
      ('drift_master', 'استاد دریفت', 'ثبت پنج دریفت موفق', Icons.tire_repair),
      ('weekly_champion', 'قهرمان هفتگی', 'دریافت جایزه رویداد هفتگی', Icons.workspace_premium),
    ];
    final unlocked = awards.where((award) => _unlockedAchievements.contains(award.$1)).length;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF171018),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: const Color(0xFFFF79B8).withValues(alpha: .45))),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.emoji_events, color: Color(0xFFFFC857), size: 28),
              const SizedBox(width: 9),
              const Expanded(child: Text('تالار افتخارات راننده', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17))),
              IconButton(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close, color: Colors.white70)),
            ]),
            Text('$unlocked از ${awards.length} نشان دریافت شده • $_raceWins پیروزی', style: const TextStyle(color: Colors.white60, fontSize: 11)),
            const SizedBox(height: 10),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: unlocked / awards.length, minHeight: 8, backgroundColor: Colors.white12, color: const Color(0xFFFFC857))),
            const SizedBox(height: 12),
            const Text('رکوردهای تاریخی راننده', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 6),
            Text('ثبت رکورد کلی: ${_formatRecordDate(_allTimeBestAt)}', style: const TextStyle(color: Colors.white54, fontSize: 10)),
            const SizedBox(height: 5),
            Row(children: [
              Expanded(child: _hallRecordCard('بهترین امتیاز', '${_bestHistoricalScore()}', Icons.speed)),
              const SizedBox(width: 7),
              Expanded(child: _hallRecordCard('مجموع پیروزی‌ها', '$_raceWins', Icons.emoji_events)),
            ]),
            const Text('مقایسه عملکرد خودروها', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 6),
            ..._rankedCarIndices().asMap().entries.map((entry) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: _carComparisonCard(entry.value, entry.key + 1),
            )),
            const SizedBox(height: 8),
            ...List.generate(_cars.length, (index) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(_cars[index], style: const TextStyle(color: Colors.white70, fontSize: 11))),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('رکورد ${_bestScoreForCar(index)} • ${_winsForCar(index)} برد', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 10)),
                  Text('ثبت: ${_formatRecordDate(_allTimeCarBestAt[index])}', style: const TextStyle(color: Colors.white38, fontSize: 9)),
                ]),
              ]),
            )),
            const SizedBox(height: 12),
            const Text('سوابق فصل‌های گذشته', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 6),
            if (_seasonHistory.isEmpty)
              const Text('پس از پایان نخستین فصل، کارنامه آن در این بخش ثبت می‌شود.', style: TextStyle(color: Colors.white54, fontSize: 10))
            else
              ..._seasonHistory.take(4).map((record) {
                final parts = record.split('|');
                if (parts.length < 5) return const SizedBox.shrink();
                return Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
                  Expanded(child: Text(parts[0], style: const TextStyle(color: Colors.white70, fontSize: 11))),
                  Text('${parts[4]} • ${parts[2]} امتیاز • ${parts[3]} برد', style: const TextStyle(color: Color(0xFFFF79B8), fontSize: 10)),
                ]));
              }),
            const SizedBox(height: 12),
            Flexible(child: SingleChildScrollView(child: Column(children: awards.map((award) {
              final earned = _unlockedAchievements.contains(award.$1);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(color: earned ? const Color(0xFF33252B) : const Color(0xFF211B23), borderRadius: BorderRadius.circular(14), border: Border.all(color: earned ? const Color(0xFFFFC857).withValues(alpha: .55) : Colors.white12)),
                child: Row(children: [
                  Icon(award.$4, color: earned ? const Color(0xFFFFC857) : Colors.white30, size: 25),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(award.$2, style: TextStyle(color: earned ? Colors.white : Colors.white54, fontWeight: FontWeight.bold, fontSize: 12)),
                    Text(award.$3, style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  ])),
                  Icon(earned ? Icons.verified : Icons.lock_outline, color: earned ? Colors.greenAccent : Colors.white30, size: 18),
                ]),
              );
            }).toList())),
            const SizedBox(height: 4),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('بستن', style: TextStyle(color: Color(0xFFFF79B8))))),
          ]),
        ),
      ),
    );
  }

  Widget _hallRecordCard(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFF2A2029),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFFFC857).withValues(alpha: .28)),
    ),
    child: Row(children: [
      Icon(icon, color: const Color(0xFFFFC857), size: 19),
      const SizedBox(width: 7),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 9)),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
      ])),
    ]),
  );

  Widget _achievementRow(String id, String title) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(children: [
      Icon(_unlockedAchievements.contains(id) ? Icons.verified : Icons.lock_outline,
        color: _unlockedAchievements.contains(id) ? Colors.greenAccent : Colors.white38, size: 16),
      const SizedBox(width: 7),
      Text(title, style: TextStyle(color: _unlockedAchievements.contains(id) ? Colors.white : Colors.white54, fontSize: 12)),
      const Spacer(),
      Text(_unlockedAchievements.contains(id) ? 'باز شده' : 'قفل', style: const TextStyle(color: Colors.white38, fontSize: 10)),
    ]),
  );

  Widget _stat(String label, String value) => Container(
    constraints: const BoxConstraints(minWidth: 88),
    padding: const EdgeInsets.symmetric(horizontal:12,vertical:10),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors:[Color(0xFF3A1B35),Color(0xFF1B1420)]),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color:const Color(0xFFFF4FA3).withValues(alpha:.24)),
    ),
    child: Column(children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
      const SizedBox(height:3),
      Text(value, style: const TextStyle(color: Color(0xFFFF4FA3), fontSize: 19, fontWeight: FontWeight.w900)),
    ]),
  );

  Widget _meter(String label, double value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      SizedBox(width: 90, child: Text(label, style: const TextStyle(color: Colors.white70))),
      Expanded(child: LinearProgressIndicator(value: value.clamp(0.0, 1.0).toDouble(), color: color, backgroundColor: Colors.white12, minHeight: 8)),
    ]),
  );
}
