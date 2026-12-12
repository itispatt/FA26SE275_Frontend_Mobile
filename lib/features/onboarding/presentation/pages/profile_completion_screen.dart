import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/profile_service.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../profile/data/models/customer_profile_model.dart';
import '../../../profile/data/models/update_profile_dto.dart';
import '../../../profile/domain/entities/customer_profile.dart';
import '../../../profile/presentation/profile_labels.dart';
import '../../data/onboarding_store.dart';

/// Shown after sign-in (see `AuthSession.needsProfileCompletion`) in two
/// steps: personal info (phone*, date of birth, gender), then baking profile
/// (skill level*, hobbies, allergens, diet). Required fields (*) can't be skipped; when they
/// are already filled the whole screen can be dismissed with "Để sau".
class ProfileCompletionScreen extends StatefulWidget {
  const ProfileCompletionScreen({super.key});

  @override
  State<ProfileCompletionScreen> createState() => _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  final _profileService = ProfileService();
  final _onboarding = OnboardingStore();
  final _phone = TextEditingController();

  bool _isLoading = true;
  String? _loadError;
  bool _isSaving = false;
  int _step = 0;
  bool _phoneSubmitted = false;

  /// True when a required field was missing on load: no "Để sau".
  bool _requiredMissing = true;
  CustomerProfile? _initial;
  List<Hobby> _allHobbies = const [];

  /// Active catalog plus any allergen already on the profile (an inactive one
  /// would otherwise vanish from the list and be dropped on save).
  List<Allergen> _allergenOptions = const [];

  DateTime? _dateOfBirth;
  Gender? _gender;
  SkillLevel? _skillLevel;
  final Set<String> _hobbyIds = {};
  final Set<String> _allergenIds = {};
  DietPreference _diet = DietPreference.none;

  static List<Allergen> _mergeAllergens(List<Allergen> active, List<Allergen> declared) {
    final byId = {for (final a in active) a.id: a};
    for (final a in declared) {
      byId.putIfAbsent(a.id, () => a);
    }
    return byId.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        _profileService.get(),
        _profileService.getAllHobbies(),
        // Optional step: a failure just leaves only the declared allergens.
        _profileService.getAllAllergens().catchError((_) => const <Allergen>[]),
      ]);
      final profile = results[0] as CustomerProfile;
      if (!mounted) return;
      setState(() {
        _initial = profile;
        _allHobbies = results[1] as List<Hobby>;
        _allergenOptions = _mergeAllergens(results[2] as List<Allergen>, profile.allergens);
        _allergenIds
          ..clear()
          ..addAll(profile.allergens.map((a) => a.id));
        _diet = profile.dietPreference;
        _requiredMissing = OnboardingStore.isMissingRequired(profile);
        _phone.text = profile.phone;
        _dateOfBirth = profile.dateOfBirth == null ? null : DateTime.tryParse(profile.dateOfBirth!);
        _gender = profile.gender;
        _skillLevel = profile.skillLevel;
        _hobbyIds
          ..clear()
          ..addAll(profile.hobbies.map((h) => h.id));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Không tải được thông tin hồ sơ. Vui lòng thử lại.';
        _isLoading = false;
      });
    }
  }

  bool get _phoneValid => phonePattern.hasMatch(normalizePhone(_phone.text));

  String? get _phoneError {
    if (!_phoneSubmitted || _phoneValid) return null;
    return _phone.text.trim().isEmpty
        ? 'Vui lòng nhập số điện thoại.'
        : 'Số điện thoại không hợp lệ (vd. 0901234567 hoặc +84901234567).';
  }

  void _next() {
    setState(() => _phoneSubmitted = true);
    if (_phoneValid) setState(() => _step = 1);
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 20),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Chọn ngày sinh',
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _save() async {
    final initial = _initial;
    final skillLevel = _skillLevel;
    if (initial == null || skillLevel == null) return;

    final dob = _dateOfBirth == null ? '' : dateOfBirthToJson(_dateOfBirth!);
    final gender = _gender == null ? '' : genderToJson(_gender!);
    final initialHobbyIds = initial.hobbies.map((h) => h.id).toSet();
    final hobbiesChanged =
        _hobbyIds.length != initialHobbyIds.length || !_hobbyIds.containsAll(initialHobbyIds);
    final initialAllergenIds = initial.allergens.map((a) => a.id).toSet();
    final allergensChanged =
        _allergenIds.length != initialAllergenIds.length || !_allergenIds.containsAll(initialAllergenIds);

    setState(() => _isSaving = true);
    try {
      await _profileService.update(
        UpdateProfileDTO(
          phone: normalizePhone(_phone.text),
          // Only send what changed, so an unrecognized stored value (e.g. a
          // free-form gender from the web) isn't wiped by an untouched field.
          dateOfBirth: dob != (initial.dateOfBirth ?? '') ? dob : null,
          gender: _gender != initial.gender ? gender : null,
          skillLevel: skillLevel != initial.skillLevel ? skillLevel : null,
          hobbyIds: hobbiesChanged ? _hobbyIds.toList() : null,
          allergenIds: allergensChanged ? _allergenIds.toList() : null,
          dietPreference: _diet != initial.dietPreference ? _diet : null,
        ),
      );
      await _finish();
    } catch (e) {
      if (!mounted) return;
      final code = backendErrorCode(e);
      final message = switch (code) {
        'INVALID_HOBBY_SELECTION' => 'Một số sở thích không còn khả dụng. Danh sách đã được tải lại, vui lòng chọn lại.',
        'INVALID_ALLERGEN_SELECTION' =>
          'Một số chất gây dị ứng không còn khả dụng. Danh sách đã được tải lại, vui lòng chọn lại.',
        _ => backendErrorMessage(e) ?? 'Không lưu được thông tin. Vui lòng thử lại.',
      };
      if (code == 'INVALID_ALLERGEN_SELECTION') {
        final active = await _profileService.getAllAllergens().catchError((_) => const <Allergen>[]);
        if (!mounted) return;
        setState(() {
          _allergenOptions = _mergeAllergens(active, initial.allergens);
          _allergenIds.removeWhere((id) => !_allergenOptions.any((a) => a.id == id));
        });
      }
      if (code == 'INVALID_HOBBY_SELECTION') {
        final hobbies = await _profileService.getAllHobbies().catchError((_) => _allHobbies);
        if (!mounted) return;
        setState(() {
          _allHobbies = hobbies;
          _hobbyIds.removeWhere((id) => !hobbies.any((h) => h.id == id));
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Saving or "Để sau": remember it for this account, then go home.
  Future<void> _finish() async {
    final session = AuthScope.of(context);
    final router = GoRouter.of(context);
    final userId = session.user?.id;
    if (userId != null) await _onboarding.markSeen(userId);
    session.completeProfile();
    router.go(RoutePaths.customerHome);
  }

  Future<void> _logout() async {
    final session = AuthScope.of(context);
    final router = GoRouter.of(context);
    await session.service.logout();
    session.signOut();
    router.go(RoutePaths.guestHome);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Required info gates the app: the system back gesture steps back
      // within this screen instead of leaving it.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == 1) setState(() => _step = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: _step == 1 && !_isSaving
              ? IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Quay lại', onPressed: () => setState(() => _step = 0))
              : null,
          title: Text('Bước ${_step + 1}/2'),
          actions: [
            if (!_isLoading && _loadError == null && !_requiredMissing)
              TextButton(onPressed: _isSaving ? null : _finish, child: const Text('Để sau')),
          ],
        ),
        body: SafeArea(child: _buildBody(context)),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) return const _ProfileCompletionSkeleton();
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              AppButton(label: 'Thử lại', onPressed: _load),
              TextButton(onPressed: _logout, child: const Text('Đăng xuất')),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        ...(_step == 0 ? _personalStep(context) : _bakingStep(context)),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: TextButton(onPressed: _isSaving ? null : _logout, child: const Text('Đăng xuất')),
        ),
      ],
    );
  }

  List<Widget> _personalStep(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return [
      Text('Thông tin cá nhân', style: theme.headlineSmall),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'Bổ sung vài thông tin để chúng tôi liên hệ về đơn hàng và phục vụ bạn tốt hơn. '
        'Mục có dấu * là bắt buộc.',
        style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
      ),
      const SizedBox(height: AppSpacing.lg),
      AppInput(
        controller: _phone,
        label: 'Số điện thoại *',
        hintText: '0901234567',
        keyboardType: TextInputType.phone,
        errorText: _phoneError,
        onChanged: (_) {
          if (_phoneSubmitted) setState(() {});
        },
      ),
      const SizedBox(height: AppSpacing.md),
      Text('Ngày sinh', style: theme.labelLarge),
      const SizedBox(height: 6),
      OutlinedButton.icon(
        onPressed: _pickDateOfBirth,
        icon: const Icon(Icons.cake_outlined),
        label: Align(
          alignment: Alignment.centerLeft,
          child: Text(_dateOfBirth == null ? 'Chọn ngày sinh' : formatDateOfBirth(dateOfBirthToJson(_dateOfBirth!))),
        ),
      ),
      if (_dateOfBirth != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: () => setState(() => _dateOfBirth = null), child: const Text('Xoá ngày sinh')),
        ),
      const SizedBox(height: AppSpacing.md),
      Text('Giới tính', style: theme.labelLarge),
      const SizedBox(height: 6),
      Wrap(
        spacing: AppSpacing.sm,
        children: [
          for (final gender in Gender.values)
            AppChip.choice(
              label: genderLabel(gender),
              selected: _gender == gender,
              // Tapping the selected chip again clears it (field is optional).
              onSelected: (selected) => setState(() => _gender = selected ? gender : null),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      AppButton(label: 'Tiếp tục', onPressed: _next),
    ];
  }

  List<Widget> _bakingStep(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return [
      Text('Sở thích làm bánh', style: theme.headlineSmall),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'Giúp chúng tôi gợi ý công thức hợp với bạn.',
        style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text('Trình độ làm bánh *', style: theme.labelLarge),
      const SizedBox(height: AppSpacing.sm),
      for (final level in SkillLevel.values) ...[
        AppCard(
          onTap: _isSaving ? null : () => setState(() => _skillLevel = level),
          child: Row(
            children: [
              Icon(
                _skillLevel == level ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: _skillLevel == level ? AppColors.primary : AppColors.mutedForeground,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(skillLevelLabel(level), style: theme.titleSmall),
                    Text(
                      skillLevelDescription(level),
                      style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      const SizedBox(height: AppSpacing.md),
      Text('Sở thích (chọn nhiều)', style: theme.labelLarge),
      const SizedBox(height: AppSpacing.sm),
      if (_allHobbies.isEmpty)
        Text('Chưa có sở thích nào để chọn.', style: theme.bodySmall)
      else
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final hobby in _allHobbies)
              AppChip.filter(
                label: hobby.name,
                selected: _hobbyIds.contains(hobby.id),
                onSelected: _isSaving
                    ? null
                    : (selected) => setState(() {
                        if (selected) {
                          _hobbyIds.add(hobby.id);
                        } else {
                          _hobbyIds.remove(hobby.id);
                        }
                      }),
              ),
          ],
        ),
      // Hidden while the catalog is empty (right after deploy, before an admin fills it).
      if (_allergenOptions.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        Text('Dị ứng (không bắt buộc)', style: theme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Món đề xuất cho bạn sẽ bỏ qua các món chứa chất bạn chọn.',
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final allergen in _allergenOptions)
              AppChip.filter(
                label: allergen.active ? allergen.name : '${allergen.name} (ngừng sử dụng)',
                selected: _allergenIds.contains(allergen.id),
                onSelected: _isSaving || (!_allergenIds.contains(allergen.id) && _allergenIds.length >= 20)
                    ? null
                    : (selected) => setState(() {
                        if (selected) {
                          _allergenIds.add(allergen.id);
                        } else {
                          _allergenIds.remove(allergen.id);
                        }
                      }),
              ),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      Text('Chế độ ăn (không bắt buộc)', style: theme.labelLarge),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final diet in DietPreference.values)
            AppChip.choice(
              label: dietPreferenceLabel(diet),
              selected: _diet == diet,
              onSelected: _isSaving ? null : (_) => setState(() => _diet = diet),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
      if (_skillLevel == null)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            'Chọn trình độ làm bánh để hoàn tất.',
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
            textAlign: TextAlign.center,
          ),
        ),
      AppButton(
        label: _isSaving ? 'Đang lưu…' : 'Hoàn tất',
        isLoading: _isSaving,
        onPressed: _skillLevel == null || _isSaving ? null : _save,
      ),
    ];
  }
}

/// Placeholder for step 1 while the profile loads: heading + intro, a text
/// input, date-of-birth button, gender chips and the "Tiếp tục" button.
class _ProfileCompletionSkeleton extends StatelessWidget {
  const _ProfileCompletionSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải hồ sơ',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: const [
          AppSkeleton(width: 200, height: 24, borderRadius: 8),
          SizedBox(height: AppSpacing.sm),
          LinesSkeleton(lines: 2),
          SizedBox(height: AppSpacing.lg),
          FormFieldSkeleton(labelWidth: 104),
          SizedBox(height: AppSpacing.md),
          FormFieldSkeleton(labelWidth: 72, fieldHeight: 40),
          SizedBox(height: AppSpacing.md),
          AppSkeleton(width: 64, height: 14, borderRadius: 7),
          SizedBox(height: 6),
          Row(
            children: [
              AppSkeleton(width: 56, height: 32, borderRadius: AppRadius.sm),
              SizedBox(width: AppSpacing.sm),
              AppSkeleton(width: 48, height: 32, borderRadius: AppRadius.sm),
              SizedBox(width: AppSpacing.sm),
              AppSkeleton(width: 56, height: 32, borderRadius: AppRadius.sm),
            ],
          ),
          SizedBox(height: AppSpacing.xl),
          AppSkeleton(height: 44, borderRadius: AppRadius.md),
        ],
      ),
    );
  }
}
