import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dev_cleaner/data/home_model.dart';

import '../../data/home_group.dart';

class HomeCubit extends Cubit<HomeModel?> {
  HomeCubit() : super(null) {
    initData();
  }

  @override
  Future<void> close() {
    // _currentEntries.cancel();
    return super.close();
  }

  Future<void> initData() async {
    // Start with empty workflows - users will import or create their own
    final data = HomeModel(
      name: "My Workflows",
      description: "Organize and run your command-line workflows",
      groups: [],
    );
    emit(data);
  }

  /// Add a new group to the current state
  void addGroup(HomeGroup group) {
    final currentState = state;
    if (currentState == null) return;

    final updatedGroups = [...currentState.groups, group];
    final newState = HomeModel(
      name: currentState.name,
      description: currentState.description,
      groups: updatedGroups,
    );
    emit(newState);
  }

  /// Update all groups in the current state
  void updateGroups(List<HomeGroup> groups) {
    final currentState = state;
    if (currentState == null) return;

    final newState = HomeModel(
      name: currentState.name,
      description: currentState.description,
      groups: groups,
    );
    emit(newState);
  }
}
