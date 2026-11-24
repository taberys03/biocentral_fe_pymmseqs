import time
import logging
import threading

from typing import Generator


def run_subtask_util(subtask) -> Generator:
    updates = []
    task_result = []

    def callback(dto):
        updates.append(dto)

    def _run_task():
        try:
            result = subtask.run_task(callback)
        except Exception as e:
            # Without this, the exception only ends the thread and callers report a generic error.
            # Local import, task_interface imports this module
            from .task_interface import TaskDTO

            logging.getLogger(__name__).exception(f"Subtask {type(subtask).__name__} failed")
            result = TaskDTO.errored(f"{type(e).__name__}: {e}")
        task_result.append(result)

    # Run in thread to avoid blocking
    thread = threading.Thread(target=lambda: _run_task(), daemon=True)
    thread.start()

    # TODO Add TTL for thread
    last_update_count = 0
    while thread.is_alive():
        if len(updates) > last_update_count:
            for i in range(last_update_count, len(updates)):
                yield updates[i]
            last_update_count = len(updates)
        time.sleep(1)

    # Get final result if not already yielded
    if len(updates) > last_update_count:
        for i in range(last_update_count, len(updates)):
            yield updates[i]

    # Make sure thread is done
    thread.join(timeout=0.5)

    if len(task_result) == 1 and task_result[0] is not None:
        yield task_result[0]
