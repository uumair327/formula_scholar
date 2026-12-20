import 'package:flutter_test/flutter_test.dart';
import 'package:formula_scholar/core/core.dart';
import 'package:formula_scholar/features/onboarding/domain/domain.dart';
import 'package:formula_scholar/features/onboarding/presentation/cubit/onboarding_cubit.dart';
import 'package:formula_scholar/features/onboarding/presentation/cubit/onboarding_state.dart';
import 'package:formula_scholar/features/profile/domain/domain.dart';

class _FakeOnboardingRepository implements OnboardingRepositoryPort {
  @override
  Future<Result<PaginatedResponse<Country>>> getCountries({
    int limit = 20,
    String? startAfterId,
  }) async {
    return const Success(
      PaginatedResponse(
        data: [
          Country(id: 'IN', name: 'India', isoCode: 'IN', flagUrl: '🇮🇳'),
        ],
        hasMore: false,
      ),
    );
  }

  @override
  Future<Result<PaginatedResponse<StateRegion>>> getStates(
    String countryId, {
    int limit = 20,
    String? startAfterId,
  }) async {
    return const Success(
      PaginatedResponse(
        data: [
          StateRegion(
            id: 'MH',
            countryId: 'IN',
            name: 'Maharashtra',
            stateCode: 'MH',
          ),
          StateRegion(
            id: 'KA',
            countryId: 'IN',
            name: 'Karnataka',
            stateCode: 'KA',
          ),
        ],
        hasMore: false,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCurriculumRepository implements CurriculumRepositoryPort {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileRepository implements ProfileRepositoryPort {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('loadCountries auto-selects India and Maharashtra', () async {
    final onboardingRepository = _FakeOnboardingRepository();
    final cubit = OnboardingCubit(
      getCountries: GetCountriesUseCase(onboardingRepository),
      getStates: GetStatesUseCase(onboardingRepository),
      getBoards: GetBoardsUseCase(onboardingRepository),
      getGrades: GetGradesUseCase(onboardingRepository),
      saveCurriculum: SaveCurriculumUseCase(_FakeCurriculumRepository()),
      updateStudyGoal: UpdateStudyGoalUseCase(
        repository: _FakeProfileRepository(),
      ),
    );

    await cubit.loadCountries();

    expect(cubit.state.status, OnboardingStatus.loaded);
    expect(cubit.state.selectedCountry?.name, 'India');
    expect(cubit.state.selectedState?.name, 'Maharashtra');
  });
}
