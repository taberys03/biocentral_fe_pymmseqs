import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

sealed class BiocentralCommandEvent {
  BiocentralCommandEvent();
}

final class BiocentralCommandExecuteEvent<R> extends BiocentralCommandEvent {
  final BiocentralCommand<R> command; // Command to execute
  final Widget Function(BiocentralCommandLog)? visualizeResult;
  final bool autoAccept; // Automatically accept the result after calculation successfully finished
  final String? origin; // UI element that started the command (e.g. command widget name), used to show its running state
  // Called after the result was accepted (automatically or in the Activity panel), e.g. to offer the next step
  final VoidCallback? onAccepted;

  BiocentralCommandExecuteEvent(
      {required this.command,
      required this.visualizeResult,
      required this.autoAccept,
      this.origin,
      this.onAccepted}); // Function to visualize result (progress)
}

final class BiocentralCommandAcceptResultEvent extends BiocentralCommandEvent {
  BiocentralCommandAcceptResultEvent();
}

final class BiocentralCommandDiscardResultEvent extends BiocentralCommandEvent {
  BiocentralCommandDiscardResultEvent();
}

@immutable
class BiocentralCommandState extends Equatable {
  final BiocentralCommand? _currentCommand; // Command to be executed, should not be used in UI
  final BiocentralCommandLog? currentCommandLog;
  final Widget Function(BiocentralCommandLog)? visualizeResult; // Function to visualize result (progress)
  final String? origin; // UI element that started the command, see BiocentralCommandExecuteEvent

  const BiocentralCommandState(this._currentCommand, this.currentCommandLog, this.visualizeResult, [this.origin]);

  const BiocentralCommandState.idle()
      : _currentCommand = null,
        currentCommandLog = null,
        visualizeResult = null,
        origin = null;

  const BiocentralCommandState.start(this._currentCommand, this.visualizeResult, [this.origin])
      : currentCommandLog = null;

  BiocentralCommandState update(BiocentralCommandLog commandLog) {
    return BiocentralCommandState(_currentCommand, commandLog, visualizeResult, origin);
  }

  bool isIdle() {
    return currentCommandLog == null;
  }

  bool isOperating() {
    return currentCommandLog?.commandStatus == BiocentralCommandStatus.operating;
  }

  bool isBusy() {
    if (_currentCommand == null) {
      return false;
    }
    if (currentCommandLog == null) {
      return true;
    }
    return currentCommandLog!.commandStatus != BiocentralCommandStatus.finished &&
        currentCommandLog!.commandStatus != BiocentralCommandStatus.errored;
  }

  bool isFinished() {
    return currentCommandLog?.commandStatus == BiocentralCommandStatus.finished;
  }

  bool isErrored() {
    return currentCommandLog?.commandStatus == BiocentralCommandStatus.errored;
  }

  @override
  List<Object?> get props => [_currentCommand, currentCommandLog, visualizeResult, origin];
}

class BiocentralCommandBloc extends Bloc<BiocentralCommandEvent, BiocentralCommandState> {
  final EventBus _eventBus;
  final BiocentralCommandLogRepository _commandLogRepository;

  VoidCallback? _onAccepted; // Of the current command, see BiocentralCommandExecuteEvent

  BiocentralCommandBloc(this._eventBus, this._commandLogRepository) : super(const BiocentralCommandState.idle()) {
    on<BiocentralCommandExecuteEvent>((event, emit) async {
      // TODO CHECK THAT NOTHING IS RUNNING ALREADY
      final commandState = BiocentralCommandState.start(event.command, event.visualizeResult, event.origin);
      _onAccepted = event.onAccepted;
      emit(commandState);
      try {
        await event.command.execute().forEach((commandLog) {
          emit(commandState.update(commandLog));
        });
      } catch (e, stackTrace) {
        // An exception inside the command would otherwise leave it running forever without an error
        logger.e('Command ${event.command.typeName} failed', error: e, stackTrace: stackTrace);
        final BiocentralCommandLog lastLog = state.currentCommandLog ?? event.command.initLog();
        emit(commandState.update(lastLog.errored(error: 'Unexpected error: $e')));
      }
      // A failed command keeps its error card in the Activity panel instead of being accepted
      if (event.autoAccept && !state.isErrored()) {
        add(BiocentralCommandAcceptResultEvent());
      }
    });

    on<BiocentralCommandAcceptResultEvent>((event, emit) async {
      state._currentCommand?.acceptResult(state.currentCommandLog);
      _commandLogRepository.logCommand(state.currentCommandLog);
      final VoidCallback? onAccepted = _onAccepted;
      _onAccepted = null;
      emit(const BiocentralCommandState.idle());
      onAccepted?.call();
    });

    on<BiocentralCommandDiscardResultEvent>((event, emit) async {
      _onAccepted = null;
      emit(const BiocentralCommandState.idle());
    });
  }

  // TODO DEPRECATED FUNCTIONS
  void syncWithDatabases(
    Map<String, BioEntity> entities, {
    DatabaseImportMode importMode = DatabaseImportMode.defaultMode,
  }) async {
    _eventBus.fire(BiocentralDatabaseSyncEvent(entities, importMode));
  }

  void updateDatabases() async {
    _eventBus.fire(BiocentralDatabaseUpdatedEvent());
  }

  void finishedResumableCommand(BiocentralCommandLog finishedCommand) async {
    _eventBus.fire(BiocentralResumableCommandFinishedEvent(finishedCommand));
  }
}
