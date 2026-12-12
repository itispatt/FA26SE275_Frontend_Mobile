import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/api/profile_service.dart';
import '../../../../core/api/loyalty_service.dart';
import '../../data/models/customer_profile_model.dart';
import '../../data/models/update_profile_dto.dart';
import '../../domain/entities/customer_profile.dart';
import '../../../onboarding/data/onboarding_store.dart';
import '../profile_labels.dart';
import 'customer_addresses_screen.dart';

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  final _profileService = ProfileService();
  final _recipeService = RecipeService();
  final _loyaltyService = LoyaltyService();

  bool _isLoading = true;
  bool _isEditing = false;
  String? _error;

  CustomerProfile _profile = const CustomerProfile(phone: '', address: '');
  List<Hobby> _allHobbies = [];

  /// Active catalog only; the customer's own list can also hold inactive ones.
  List<Allergen> _allAllergens = [];
  bool _isSavingAllergens = false;
  bool _isSavingDiet = false;

  /// BE `UpdateCustomerAllergensRequest.allergenIds` @Size(max = 20).
  static const _maxAllergens = 20;
  int? _loyaltyBalance;

  late final _phone = TextEditingController();
  late final _address = TextEditingController();
  SkillLevel? _skillLevel;
  DateTime? _dateOfBirth;
  Gender? _gender;
  bool _phoneSubmitted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [refresh] is pull-to-refresh: the profile stays on screen and a
  /// failure keeps it, showing a SnackBar. A failed first load shows the
  /// error state instead of leaving the skeleton up forever.
  Future<void> _load({bool refresh = false}) async {
    if (!refresh && !_isLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    final CustomerProfile profile;
    final List<Hobby> allHobbies;
    try {
      profile = await _profileService.get();
      allHobbies = await _profileService.getAllHobbies();
    } catch (e) {
      if (!mounted) return;
      if (refresh && _error == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể làm mới hồ sơ.'))));
      } else {
        setState(() {
          _error = displayErrorMessage(e, fallback: 'Không thể tải hồ sơ.');
          _isLoading = false;
        });
      }
      return;
    }
    // Only feeds the "add allergen" chips; a failure keeps the last list
    // instead of blocking the profile.
    final allAllergens = await _profileService.getAllAllergens().catchError((_) => _allAllergens);
    // Only feeds [RecipeService.bookmarkCount]; a failure leaves the count
    // blank instead of blocking the profile.
    await _recipeService.refreshBookmarkedIds().then<void>((_) {}).catchError((_) {});
    // Loyalty balance is a nice-to-have on this screen — a hiccup here
    // shouldn't block the rest of the profile from loading.
    final loyaltyBalance = await _loyaltyService.getBalance().then<int?>((b) => b.balance).catchError((_) => null);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _allHobbies = allHobbies;
      _allAllergens = allAllergens;
      _loyaltyBalance = loyaltyBalance;
      _phone.text = profile.phone;
      _address.text = profile.address;
      _skillLevel = profile.skillLevel;
      _dateOfBirth = _parseDob(profile.dateOfBirth);
      _gender = profile.gender;
      _isLoading = false;
      _error = null;
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  /// Phone is a required profile field (see [OnboardingStore]), so it can't
  /// be cleared or saved in a format the backend would reject.
  String? get _phoneError {
    if (!_phoneSubmitted || phonePattern.hasMatch(normalizePhone(_phone.text))) return null;
    return _phone.text.trim().isEmpty
        ? 'Vui lòng nhập số điện thoại.'
        : 'Số điện thoại không hợp lệ (vd. 0901234567 hoặc +84901234567).';
  }

  static DateTime? _parseDob(String? value) => value == null ? null : DateTime.tryParse(value);

  bool get _dobChanged {
    final current = _dateOfBirth == null ? null : dateOfBirthToJson(_dateOfBirth!);
    final saved = _parseDob(_profile.dateOfBirth);
    return current != (saved == null ? null : dateOfBirthToJson(saved));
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
    setState(() => _phoneSubmitted = true);
    if (_phoneError != null) return;
    final updated = await _profileService.update(
      UpdateProfileDTO(
        phone: normalizePhone(_phone.text),
        address: _address.text.trim(),
        // Only send skill level when the user actually changed it, so editing
        // the phone number never writes a level the user didn't pick.
        skillLevel: _skillLevel != _profile.skillLevel ? _skillLevel : null,
        // Same idea for date of birth / gender: untouched fields aren't sent,
        // and '' clears a field the user removed.
        dateOfBirth: _dobChanged ? (_dateOfBirth == null ? '' : dateOfBirthToJson(_dateOfBirth!)) : null,
        gender: _gender != _profile.gender ? (_gender == null ? '' : genderToJson(_gender!)) : null,
      ),
    );
    if (!mounted) return;
    setState(() {
      _profile = updated;
      _isEditing = false;
      _phoneSubmitted = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu hồ sơ')));
  }

  void _cancelEdit() {
    setState(() {
      _phone.text = _profile.phone;
      _address.text = _profile.address;
      _skillLevel = _profile.skillLevel;
      _dateOfBirth = _parseDob(_profile.dateOfBirth);
      _gender = _profile.gender;
      _isEditing = false;
      _phoneSubmitted = false;
    });
  }

  /// Hobbies are saved as they're tapped, so they never count as unsaved.
  bool get _hasUnsavedChanges =>
      _phone.text != _profile.phone ||
      _address.text != _profile.address ||
      _skillLevel != _profile.skillLevel ||
      _gender != _profile.gender ||
      _dobChanged;

  /// Shared by the X button, "Hủy" and system Back.
  Future<void> _leaveEditMode() async {
    if (_hasUnsavedChanges) {
      final discard = await confirmDiscard(
        context,
        title: 'Bỏ thay đổi?',
        message: 'Các thay đổi trong hồ sơ sẽ không được lưu.',
      );
      if (!discard || !mounted) return;
    }
    _cancelEdit();
  }

  /// State only changes after the server accepts the update, so a failed
  /// request leaves the chips as they were; the error is shown in a SnackBar.
  Future<void> _updateHobbies(List<String> hobbyIds, String failMessage) async {
    try {
      final updated = await _profileService.update(UpdateProfileDTO(hobbyIds: hobbyIds));
      if (!mounted) return;
      setState(() => _profile = updated);
    } catch (e) {
      if (!mounted) return;
      // The backend replaces the whole list and rejects it if any id is an
      // inactive hobby, without saying which. `_allHobbies` is active-only, so
      // a selected hobby missing from it was switched off by an admin.
      final activeIds = _allHobbies.map((h) => h.id).toSet();
      final stale = _profile.hobbies.where((h) => hobbyIds.contains(h.id) && !activeIds.contains(h.id)).toList();
      if (stale.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: failMessage))));
        return;
      }
      final names = stale.map((h) => '"${h.name}"').join(', ');
      final remove = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Sở thích không còn khả dụng'),
          content: Text(
            'Sở thích $names đã bị quản trị viên ngừng sử dụng nên không thể giữ lại khi cập nhật. '
            'Bạn cần gỡ ${stale.length > 1 ? 'chúng' : 'nó'} khỏi hồ sơ để tiếp tục.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Để sau')),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Gỡ và tiếp tục')),
          ],
        ),
      );
      if (remove != true || !mounted) return;
      final staleIds = stale.map((h) => h.id).toSet();
      await _updateHobbies(hobbyIds.where((id) => !staleIds.contains(id)).toList(), failMessage);
    }
  }

  Future<void> _removeHobby(Hobby hobby) => _updateHobbies(
    _profile.hobbies.where((h) => h.id != hobby.id).map((h) => h.id).toList(),
    'Không thể xoá sở thích.',
  );

  Future<void> _addHobby(Hobby hobby) =>
      _updateHobbies([..._profile.hobbies.map((h) => h.id), hobby.id], 'Không thể thêm sở thích.');

  /// Saved per tap like hobbies; the BE replaces the whole list. One request
  /// at a time, since each sends the full list built from [_profile].
  Future<void> _updateAllergens(List<String> allergenIds, String failMessage) async {
    if (_isSavingAllergens) return;
    setState(() => _isSavingAllergens = true);
    try {
      final updated = await _profileService.update(UpdateProfileDTO(allergenIds: allergenIds));
      if (!mounted) return;
      setState(() => _profile = updated);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: failMessage))));
      // An allergen switched off since the chips were built: refresh them.
      if (backendErrorCode(e) == 'INVALID_ALLERGEN_SELECTION') {
        final all = await _profileService.getAllAllergens().catchError((_) => _allAllergens);
        if (mounted) setState(() => _allAllergens = all);
      }
    } finally {
      if (mounted) setState(() => _isSavingAllergens = false);
    }
  }

  /// An inactive allergen can be kept but not picked again, so removing one
  /// is confirmed first.
  Future<void> _removeAllergen(Allergen allergen) async {
    if (!allergen.active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Gỡ chất đã ngừng sử dụng?'),
          content: Text(
            '"${allergen.name}" đã được quản trị viên ngừng sử dụng. Gỡ khỏi hồ sơ rồi thì bạn sẽ không chọn lại được.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Giữ lại')),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Gỡ')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _updateAllergens(
      _profile.allergens.where((a) => a.id != allergen.id).map((a) => a.id).toList(),
      'Không thể gỡ chất gây dị ứng.',
    );
  }

  Future<void> _addAllergen(Allergen allergen) =>
      _updateAllergens([..._profile.allergens.map((a) => a.id), allergen.id], 'Không thể thêm chất gây dị ứng.');

  /// Saved per tap like allergens.
  Future<void> _updateDiet(DietPreference diet) async {
    if (_isSavingDiet || diet == _profile.dietPreference) return;
    setState(() => _isSavingDiet = true);
    try {
      final updated = await _profileService.update(UpdateProfileDTO(dietPreference: diet));
      if (!mounted) return;
      setState(() => _profile = updated);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể cập nhật chế độ ăn.'))));
    } finally {
      if (mounted) setState(() => _isSavingDiet = false);
    }
  }

  /// Signs out even when the logout call fails (offline, account gone):
  /// [AuthService.logout] has already dropped the local tokens by then.
  Future<void> _logout() async {
    final session = AuthScope.of(context);
    try {
      await session.service.logout();
    } catch (_) {}
    session.signOut();
    if (mounted) context.go(RoutePaths.guestHome);
  }

  /// The saved diet as text; in edit mode, chips to change it.
  Widget _buildDiet(TextTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isEditing)
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final diet in DietPreference.values)
                AppChip.choice(
                  label: dietPreferenceLabel(diet),
                  selected: _profile.dietPreference == diet,
                  onSelected: _isSavingDiet ? null : (_) => _updateDiet(diet),
                ),
            ],
          )
        else
          Text(dietPreferenceLabel(_profile.dietPreference), style: theme.bodyMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Nếu chọn ăn chay, món đề xuất cho bạn chỉ gồm các món chay đã có đủ thông tin nguyên liệu.',
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
        ),
      ],
    );
  }

  /// Declared allergens as chips (inactive ones labelled); in edit mode they
  /// can be removed and the active catalog's remaining ones added.
  Widget _buildAllergens(TextTheme theme) {
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final selectedIds = _profile.allergens.map((a) => a.id).toSet();
    final addable = _allAllergens.where((a) => !selectedIds.contains(a.id)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_profile.allergens.isEmpty)
          Text('Bạn chưa khai báo chất gây dị ứng nào.', style: theme.bodyMedium)
        else
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final allergen in _profile.allergens)
                AppChip.removable(
                  label: allergen.active ? allergen.name : '${allergen.name} (ngừng sử dụng)',
                  muted: !allergen.active,
                  onDeleted: _isEditing && !_isSavingAllergens ? () => _removeAllergen(allergen) : null,
                ),
            ],
          ),
        if (_isEditing) ...[
          const SizedBox(height: AppSpacing.sm),
          if (_allAllergens.isEmpty)
            Text('Chưa có danh sách chất gây dị ứng để chọn.', style: theme.bodySmall)
          else if (_profile.allergens.length >= _maxAllergens)
            Text('Đã chọn tối đa $_maxAllergens chất.', style: theme.bodySmall)
          else if (addable.isNotEmpty) ...[
            Text('Thêm chất gây dị ứng:', style: theme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final allergen in addable)
                  AppChip.action(
                    label: allergen.name,
                    onPressed: _isSavingAllergens ? null : () => _addAllergen(allergen),
                  ),
              ],
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.sm),
        Text('Món đề xuất cho bạn sẽ bỏ qua các món chứa những chất này.', style: muted),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);
    final user = session.user;
    final theme = Theme.of(context).textTheme;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ')),
        body: const _ProfileSkeleton(),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ')),
        body: RefreshIndicator(
          onRefresh: () => _load(refresh: true),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  children: [
                    Expanded(
                      child: StateMessage.error(message: _error!, onRetry: _load),
                    ),
                    // A profile that can never load (account removed) must
                    // not trap the user on "Thử lại".
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.base),
                      child: AppButton(label: 'Đăng xuất', variant: AppButtonVariant.outline, onPressed: _logout),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PopScope(
      // While editing, Back leaves edit mode rather than the screen.
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveEditMode();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Hồ sơ'),
          actions: [
            IconButton(
              icon: Icon(_isEditing ? Icons.close : Icons.edit_outlined),
              tooltip: _isEditing ? 'Hủy chỉnh sửa' : 'Chỉnh sửa hồ sơ',
              onPressed: _isEditing ? _leaveEditMode : () => setState(() => _isEditing = true),
            ),
          ],
        ),
        body: RefreshIndicator(
          // Off while editing: reloading would wipe the unsaved form.
          notificationPredicate: _isEditing ? (_) => false : defaultScrollNotificationPredicate,
          onRefresh: () => _load(refresh: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.muted,
                  child: Text(
                    (user?.name.isNotEmpty ?? false) ? user!.name.substring(0, 1).toUpperCase() : '?',
                    style: theme.headlineSmall?.copyWith(color: AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(user?.name ?? '', style: theme.titleLarge, textAlign: TextAlign.center),
              Text(user?.email ?? '', style: theme.bodySmall, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.lg),
              Text('Thông tin cơ bản', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _isEditing
                      ? [
                          AppInput(
                            controller: _phone,
                            label: 'Số điện thoại',
                            hintText: '0901234567',
                            keyboardType: TextInputType.phone,
                            errorText: _phoneError,
                            onChanged: (_) {
                              if (_phoneSubmitted) setState(() {});
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppInput(controller: _address, label: 'Địa chỉ', hintText: 'Ví dụ: 12 Nguyễn Huệ, Quận 1', maxLines: 2),
                          const SizedBox(height: AppSpacing.sm),
                          Text('Ngày sinh', style: theme.labelLarge),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _pickDateOfBirth,
                                  icon: const Icon(Icons.cake_outlined),
                                  label: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _dateOfBirth == null
                                          ? 'Chọn ngày sinh'
                                          : formatDateOfBirth(dateOfBirthToJson(_dateOfBirth!)),
                                    ),
                                  ),
                                ),
                              ),
                              if (_dateOfBirth != null)
                                IconButton(
                                  tooltip: 'Xoá ngày sinh',
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() => _dateOfBirth = null),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text('Giới tính', style: theme.labelLarge),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: AppSpacing.sm,
                            children: [
                              for (final gender in Gender.values)
                                AppChip.choice(
                                  label: genderLabel(gender),
                                  selected: _gender == gender,
                                  // Optional field: tapping the selected chip clears it.
                                  onSelected: (selected) => setState(() => _gender = selected ? gender : null),
                                ),
                            ],
                          ),
                        ]
                      : [
                          _ReadOnlyField(icon: Icons.phone_outlined, label: 'Số điện thoại', value: _profile.phone),
                          const Divider(),
                          _ReadOnlyField(icon: Icons.location_on_outlined, label: 'Địa chỉ', value: _profile.address),
                          const Divider(),
                          _ReadOnlyField(
                            icon: Icons.cake_outlined,
                            label: 'Ngày sinh',
                            value: formatDateOfBirth(_profile.dateOfBirth),
                          ),
                          const Divider(),
                          _ReadOnlyField(
                            icon: Icons.person_outline,
                            label: 'Giới tính',
                            value: genderLabel(_profile.gender),
                          ),
                        ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Trình độ làm bánh', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                child: _isEditing
                    ? SegmentedButton<SkillLevel>(
                        segments: const [
                          ButtonSegment(value: SkillLevel.beginner, label: Text('Mới bắt đầu')),
                          ButtonSegment(value: SkillLevel.intermediate, label: Text('Trung bình')),
                          ButtonSegment(value: SkillLevel.advanced, label: Text('Nâng cao')),
                        ],
                        // Empty until the customer picks a level; once picked it
                        // can be changed but not cleared (it's a required field).
                        emptySelectionAllowed: true,
                        selected: {?_skillLevel},
                        onSelectionChanged: (value) {
                          if (value.isNotEmpty) setState(() => _skillLevel = value.first);
                        },
                      )
                    : Row(
                        children: [
                          const Icon(Icons.local_fire_department_outlined, color: AppColors.primary),
                          const SizedBox(width: AppSpacing.sm),
                          Text(skillLevelLabel(_profile.skillLevel), style: theme.bodyMedium),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Sở thích', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final hobby in _profile.hobbies)
                          AppChip.removable(
                            label: hobby.name,
                            onDeleted: _isEditing ? () => _removeHobby(hobby) : null,
                          ),
                      ],
                    ),
                    if (_isEditing) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text('Thêm sở thích:', style: theme.bodySmall),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final hobby in _allHobbies)
                            if (!_profile.hobbies.any((h) => h.id == hobby.id))
                              AppChip.action(label: hobby.name, onPressed: () => _addHobby(hobby)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Dị ứng', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              AppCard(child: _buildAllergens(theme)),
              const SizedBox(height: AppSpacing.lg),
              Text('Chế độ ăn', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              AppCard(child: _buildDiet(theme)),
              const SizedBox(height: AppSpacing.lg),
              Text('Tài khoản', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: const Text('Đơn hàng của tôi'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(RoutePaths.customerOrderHistory),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.location_on_outlined),
                      title: const Text('Địa chỉ giao hàng'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(
                        context,
                      ).push(MaterialPageRoute(builder: (_) => const CustomerAddressesScreen())),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.bookmark_border),
                      title: const Text('Công thức đã lưu'),
                      trailing: ValueListenableBuilder<int?>(
                        valueListenable: _recipeService.bookmarkCount,
                        builder: (context, count, _) => Text(count == null ? '–' : '$count'),
                      ),
                      onTap: () => context.push(RoutePaths.customerBookmarks),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.stars_outlined),
                      title: const Text('Điểm thưởng'),
                      trailing: Text(_loyaltyBalance != null ? '$_loyaltyBalance' : '—'),
                      onTap: () => context.push(RoutePaths.customerLoyaltyHistory),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.request_quote_outlined),
                      title: const Text('Yêu cầu báo giá'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(RoutePaths.customerRequestQuote),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (_isEditing)
                Row(
                  children: [
                    Expanded(
                      child: AppButton(label: 'Hủy', variant: AppButtonVariant.outline, onPressed: _leaveEditMode),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(label: 'Lưu thay đổi', onPressed: _save),
                    ),
                  ],
                )
              else
                AppButton(
                  label: 'Đăng xuất',
                  variant: AppButtonVariant.outline,
                  onPressed: _logout,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.mutedForeground),
      title: Text(label, style: Theme.of(context).textTheme.bodySmall),
      subtitle: Text(value),
    );
  }
}

/// First-load placeholder mirroring the read-only profile: avatar, name,
/// email, then the "Thông tin cơ bản" / "Trình độ làm bánh" / "Sở thích"
/// sections with the same padding and spacing.
class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  static Widget _field() {
    // Matches `_ReadOnlyField` (a dense-less ListTile: icon + label + value).
    return const SizedBox(
      height: 64,
      child: Row(
        children: [
          AppSkeleton.circle(size: 24),
          SizedBox(width: AppSpacing.base),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSkeleton(width: 80, height: 10, borderRadius: 5),
              SizedBox(height: 8),
              AppSkeleton(width: 150, height: 14, borderRadius: 7),
            ],
          ),
        ],
      ),
    );
  }

  static const _sectionTitle = AppSkeleton(width: 130, height: 16, borderRadius: 8);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải hồ sơ',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const Center(child: AppSkeleton.circle(size: 64)),
          const SizedBox(height: AppSpacing.md),
          const Center(child: AppSkeleton(width: 160, height: 20, borderRadius: 10)),
          const SizedBox(height: 6),
          const Center(child: AppSkeleton(width: 190, height: 12, borderRadius: 6)),
          const SizedBox(height: AppSpacing.lg),
          _sectionTitle,
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              children: [_field(), const Divider(), _field(), const Divider(), _field(), const Divider(), _field()],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _sectionTitle,
          const SizedBox(height: AppSpacing.sm),
          const AppCard(
            child: Row(
              children: [
                AppSkeleton.circle(size: 24),
                SizedBox(width: AppSpacing.sm),
                AppSkeleton(width: 96, height: 14, borderRadius: 7),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _sectionTitle,
          const SizedBox(height: AppSpacing.sm),
          const AppCard(
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                AppSkeleton(width: 72, height: 32, borderRadius: AppRadius.sm),
                AppSkeleton(width: 96, height: 32, borderRadius: AppRadius.sm),
                AppSkeleton(width: 64, height: 32, borderRadius: AppRadius.sm),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
