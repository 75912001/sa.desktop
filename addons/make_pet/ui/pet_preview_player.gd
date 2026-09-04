@tool
class_name MakePetPreviewPlayer
extends FramePlayer

func select_frame(index: int) -> void:
    if frame_ids.is_empty():
        return
    playing = false
    frame_index = clampi(index, 0, frame_ids.size() - 1)
    elapsed = 0.0
    queue_redraw()
    frame_entered.emit(frame_index + 1, int(frame_ids[frame_index]))
