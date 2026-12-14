class_name NightLook
extends CanvasModulate
## The night tint of an outdoor region (Slice 4 plan section 4.1): the whole
## region's canvas multiplied by [member DayNightTuning.night_tint] at night,
## white by day and always indoors. The HUD and the debug panels are on their
## own CanvasLayers, so they keep their colours. Its [Region] adds it and it
## re-reads the phase and the tuning every frame (F1 changes show at once).

func _ready() -> void:
	refresh()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var region: Region = Region.of(self)
	color = region.ambient() if region != null else Color.WHITE
