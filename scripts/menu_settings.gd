extends VBoxContainer

const FILE := "user://settings.cfg"
var config := ConfigFile.new()
var music := HSlider.new()
var effects := HSlider.new()
var fullscreen := CheckButton.new()

func _ready() -> void:
	config.load(FILE)
	add_theme_constant_override("separation",12)
	add_volume("Music",music)
	add_volume("Effects",effects)
	fullscreen.text="Fullscreen"
	fullscreen.button_pressed=config.get_value("display","fullscreen",get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN])
	add_child(fullscreen)
	apply_display(fullscreen.button_pressed)
	fullscreen.toggled.connect(func(enabled: bool):
		apply_display(enabled)
		config.set_value("display","fullscreen",enabled)
		config.save(FILE)
	)

func add_volume(bus: String, slider: HSlider) -> void:
	var label := Label.new()
	label.text="Sound Effects" if bus=="Effects" else bus
	add_child(label)
	slider.step=1
	slider.value=config.get_value("audio",bus,100)
	add_child(slider)
	apply_volume(bus,slider.value)
	slider.value_changed.connect(func(value: float):
		apply_volume(bus,value)
		config.set_value("audio",bus,value)
		config.save(FILE)
	)

func apply_volume(bus: String,value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index,value==0)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(0.001,value/100.0)))

func apply_display(enabled: bool) -> void:
	if DisplayServer.get_name()=="headless": return
	var window := get_window()
	if enabled: window.mode=Window.MODE_EXCLUSIVE_FULLSCREEN
	elif window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]: window.mode=Window.MODE_WINDOWED
