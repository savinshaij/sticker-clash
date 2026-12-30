extends CanvasLayer
class_name GameHud
## Complete Kenney-authentic HUD (Godot 4.8):
## - Light, roomy rectangular box-style buttons with stronger weight & centered text
## - Clean Title screen (character selection moved exclusively to Character window)
## - Balanced LEFT + RIGHT selection hover arrows (exact vertical center + slight downward nudge)
## - STRICTLY Row 3 NO-OUTLINE weapon-specific aim icons (never Row 2!)
## - Empty weapon slot warning indicator (no silent weapon swapping)
## - 2-12 player LAN PvP Lobby with host-controlled Win Mode, Duration, Kill Limit & Item Drops
## - Compact animated sorted in-game PvP player cards + synced top-center match timer
## - Polished Win / Game Over scoreboard with winner avatar, rankings & Quit Match support

signal start_requested(hero_id: String)
signal pause_toggled
signal quit_match_requested
signal restart_requested
signal respawn_requested
signal title_requested
signal lobby_requested
signal interact_pressed
@warning_ignore("unused_signal")
signal drop_pressed
@warning_ignore("unused_signal")
signal reload_pressed
signal slot_selected(idx: int)
signal dialogue_action(action_id: String)
@warning_ignore("unused_signal")
signal dash_pressed
signal touch_move_changed(vec: Vector2)
signal touch_aim_changed(vec: Vector2, firing: bool)
signal map_selected(idx: int)
signal profile_updated

var _radar_blips: Array = []
var _move_touch_id: int = -1
var _aim_touch_id: int = -1
var _fire_touch_id: int = -1
var _aim_zone_firing: bool = false
var _move_origin: Vector2 = Vector2.ZERO
var _aim_origin: Vector2 = Vector2.ZERO
var _last_mouse_hidden: bool = false

# Screen roots & modal panel refs for smooth pop-in transitions
var _title_root: Control
var _hud_root: Control
var _pause_root: Control
var _pause_box: Control
var _options_root: Control
var _options_box: Control
var _mp_root: Control
var _mp_box: Control
var _lobby_root: Control
var _lobby_box: Control
var _custom_root: Control
var _custom_box: Control
var _dialogue_root: Control
var _end_root: Control
var _end_box: Control
var _pvp_end_root: Control
var _pvp_end_box: Control
var _touch_root: Control
var _touch_btns_row: HBoxContainer
var _move_joy_view: Control
var _aim_joy_view: Control
var _fire_btn_view: Control
var _move_joy_vec: Vector2 = Vector2.ZERO
var _aim_joy_vec: Vector2 = Vector2.ZERO
var _damage_vignette: ColorRect
var _respawn_fade: ColorRect
var _player_screen_pos: Vector2 = Vector2(-999, -999)

# Layout Customization Editor
var _layout_editor_open: bool = false
var _layout_editor_root: Control
var _layout_canvas: Control
var _layout_selected: String = "move_joy"
var _layout_dragging: bool = false
var _layout_drag_offset: Vector2 = Vector2.ZERO
var _layout_size_slider: HSlider
var _layout_size_label: Label
var _layout_opac_slider: HSlider
var _layout_opac_label: Label
var _layout_zoom_row: HBoxContainer
var _layout_zoom_slider: HSlider
var _layout_zoom_label: Label
var _layout_bar: Control
var _layout_touch_id: int = -1
var _layout_tab_btns: Dictionary = {}
var _slot_frame: Control
var _slot_tray: NinePatchRect
var _weapon_slot_btns: Array[Button] = []
var _weapon_slot_icons: Array[TextureRect] = []
var _reload_ring: Control

# Extra refs for strictly Android-only responsive safe-area layout & customizable groups
var _hud_stats_group: Control
var _hud_tl_box: Control
var _radar_bg: Control
var _pause_btn: Button
var _title_vbox: Control
var _title_about_btn: Button
var _title_version_lbl: Label
var _about_root: Control
var _about_box: Control
var _about_hero_icon: TextureRect
var _rebind_box: Control
var _dialogue_box: Control
var _pause_sc: ScrollContainer
var _pause_android_box: VBoxContainer

# HUD elements
var _hp_fill: ColorRect
var _hp_label: Label
var _stamina_fill: ColorRect
var _stats_label: Label
var _kills_row_sp: HBoxContainer
var _kills_label: Label
var _quest_label: Label
var _wave_label: Label
var _kill_feed_label: Label
var _kill_feed_timer: float = 0.0
var _boss_box: Control
var _boss_name: Label
var _boss_fill: ColorRect
var _radar_canvas: Control
var _weapon_bar: Control
var _weapon_name_label: Label
var _weapon_info_label: Label
var _weapon_ammo_icon: TextureRect
var _reload_bg: ColorRect
var _reload_fill: ColorRect
var _slot_warn_box: Control
var _slot_warn_label: Label
var _slot_warn_idx: int = -1
var _slot_warn_timer: float = 0.0
var _interact_btn: Button

# PvP in-game timer & sorted animated player cards
var _pvp_timer_box: Control
var _pvp_timer_label: Label
var _pvp_cards_root: Control
var _pvp_cards: Dictionary = {} # peer_id -> {"panel": PanelContainer, "avatar": TextureRect, "name": Label, "kills": Label, "rank": Label, "last_pos": float}

# Dialogue & End screens
var _dlg_portrait: TextureRect
var _dlg_speaker: Label
var _dlg_text: Label
var _dlg_buttons: HBoxContainer
var _end_title: Label
var _end_cause: Label
var _end_stats: Label
var _respawn_btn: Button
var _pvp_end_winner_avatar: TextureRect
var _pvp_end_title: Label
var _pvp_end_reason: Label
var _pvp_end_list: VBoxContainer
var _pvp_rematch_btn: Button
var _pvp_lobby_btn: Button
var _pvp_end_wait_lbl: Label

# Aim reticle (STRICTLY Row 3 NO-OUTLINE!)
var _crosshair: TextureRect
var _hit_marker: TextureRect
var _reticle_reload_bg: ColorRect
var _reticle_reload_fill: ColorRect
var _reticle_recoil: float = 0.0
var _reticle_fire_flash: float = 0.0
var _hit_marker_timer: float = 0.0
var _reticle_time: float = 0.0
var _cur_aim_wid: String = "pistol"

# Balanced Dual Navigation Arrows (LEFT + RIGHT!)
var _menu_arrow_left: TextureRect
var _menu_arrow_right: TextureRect
var _menu_target_btn: Button = null
var _title_default_btn: Button = null
var _pause_default_btn: Button = null
var _pause_restart_btn: Button = null
var _pause_quit_btn: Button = null
var _end_default_btn: Button = null
var _end_again_btn: Button = null
var _last_phase: String = ""
var _arrow_t: float = 0.0
var _arrow_placed: bool = false
var _map_btn: Button = null
var _title_profile_btn: Button = null

# Options & Pause controls
var _options_open: bool = false
var _active_opt_tab: String = "input"
var _opt_tab_buttons: Dictionary = {}
var _opt_content: VBoxContainer
var _pause_controls_box: VBoxContainer
var _pause_mode_label: Label
var _waiting_rebind_action: String = ""
var _rebind_banner: Control
var _rebind_banner_label: Label
var _in_options_inline_update: bool = false
var _opt_btn_last_ms: Dictionary = {}
const TouchSlider := preload("res://scripts/touch_slider.gd")
var _opt_row_h: float = 44.0 # mobile row height, about 48 dp once scaled

# Multiplayer PvP Menu & Room Discovery
var _mp_ip_edit: LineEdit
var _mp_status_label: Label
var _mp_rooms_box: VBoxContainer

# Mini Militia Waiting Lobby (2-12 players + host match settings!)
var _lobby_title_label: Label
var _lobby_info_label: Label
var _lobby_players_box: VBoxContainer
var _lobby_map_btn: Button
var _lobby_mode_btn: Button
var _lobby_kills_row: HBoxContainer
var _lobby_kills_val: Label
var _lobby_kills_presets: Array[Button] = []
var _lobby_time_row: HBoxContainer
var _lobby_time_val: Label
var _lobby_time_presets: Array[Button] = []
var _lobby_drops_btns: Dictionary = {}
var _lobby_custom_controls: Array[Button] = []
var _lobby_start_btn: Button
var _lobby_wait_label: Label

# Character Name & Colour Customization Modal
var _custom_name_edit: LineEdit
var _custom_err_label: Label
var _custom_preview_sprite: TextureRect
var _custom_preview_name: Label
var _custom_hero_btns: Dictionary = {}
var _custom_color_btns: Array[Button] = []
var _draft_hero: String = "fox"
var _draft_color_idx: int = 0
var _custom_after_action: String = "" # "" | "mp" | "host"

func _ready() -> void:
	_build_damage_vignette()
	_build_hud()
	_build_title()
	_build_pause()
	_build_dialogue()
	_build_end()
	_build_pvp_end()
	_build_options()
	_build_multiplayer_panel()
	_build_lobby_panel()
	_build_customizer_panel()
	_build_about_panel()
	_build_rebind_banner()
	_build_touch_controls()
	_build_layout_editor()
	_build_reticle()
	_build_menu_arrows()

	GameState.hud_updated.connect(refresh)
	GameState.weapon_changed.connect(_on_weapon_changed)
	GameState.hit_confirmed.connect(_on_hit_confirmed)
	GameState.player_damaged_flash.connect(_on_damage_flash)
	GameState.slot_warning.connect(_on_slot_warning)
	GameState.slot_warning_cleared.connect(_on_slot_warning_cleared)
	GameState.pvp_kill_feed.connect(_on_pvp_kill_feed)
	GameState.pvp_timer_updated.connect(_on_pvp_timer_updated)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	SettingsManager.bindings_changed.connect(_on_bindings_changed)
	SettingsManager.layout_changed.connect(_apply_hud_layout)
	SettingsManager.camera_changed.connect(_on_camera_changed_hud)
	get_viewport().size_changed.connect(_on_viewport_resized)
	NetworkManager.connection_changed.connect(_refresh_mp_status)
	NetworkManager.lobby_updated.connect(_refresh_lobby)
	NetworkManager.rooms_updated.connect(_refresh_rooms_list)
	NetworkManager.state_error.connect(func(msg: String):
		if _mp_status_label != null:
			_mp_status_label.text = msg.to_upper()
	)

	_apply_android_responsive_ui()
	_apply_hud_layout()
	_on_weapon_changed(GameState.get_active_weapon_id())
	refresh()

func _is_android_ui() -> bool:
	return SettingsManager.is_mobile_platform()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _options_open and _is_android_ui():
		close_options()

func _on_viewport_resized() -> void:
	_apply_android_responsive_ui()
	_apply_hud_layout()

func _on_camera_changed_hud() -> void:
	if _layout_zoom_slider != null and _is_android_ui():
		_layout_zoom_slider.set_value_no_signal(SettingsManager.android_camera_zoom)
		_layout_zoom_label.text = "%.2fX" % SettingsManager.android_camera_zoom

func _get_modal_target_scale(panel: Control) -> float:
	if not _is_android_ui() or panel == null:
		return 1.0
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return 1.0
	var safe: Rect2 = SettingsManager.get_safe_rect_px(vp)
	var base_sz: Vector2 = panel.size
	if base_sz.x <= 1.0 or base_sz.y <= 1.0:
		return 1.0
	var fit_x: float = (safe.size.x - 14.0) / base_sz.x
	var fit_y: float = (safe.size.y - 12.0) / base_sz.y
	var max_fit: float = minf(fit_x, fit_y)
	var desired: float = clampf(SettingsManager.android_ui_scale, 0.85, 1.40)
	return clampf(minf(max_fit, desired), 0.55, 1.32)

func _position_modal_for_android(panel: Control, safe: Rect2) -> void:
	if panel == null:
		return
	var sc: float = _get_modal_target_scale(panel)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(sc, sc)
	panel.position = safe.get_center() - panel.size * 0.5

func _apply_android_responsive_ui() -> void:
	# STRICT DESKTOP FREEZE: never alter desktop positions, sizes, scales, or fonts!
	if not _is_android_ui():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(640, 360)
	var safe: Rect2 = SettingsManager.get_safe_rect_px(vp)
	var u_sc: float = clampf(SettingsManager.android_ui_scale, 0.85, 1.40)

	# Fit every modal strictly inside the Android safe area (cutouts / nav bars!)
	for mp in [_pause_box, _options_box, _mp_box, _lobby_box, _custom_box, _about_box, _end_box, _pvp_end_box, _rebind_box]:
		_position_modal_for_android(mp, safe)

	if _title_vbox != null:
		var tsc: float = clampf(minf((safe.size.x - 18.0) / maxf(1.0, _title_vbox.size.x), (safe.size.y - 12.0) / maxf(1.0, _title_vbox.size.y)), 0.72, 1.24)
		_title_vbox.anchor_left = 0.0
		_title_vbox.anchor_right = 0.0
		_title_vbox.anchor_top = 0.0
		_title_vbox.anchor_bottom = 0.0
		_title_vbox.pivot_offset = _title_vbox.size * 0.5
		_title_vbox.scale = Vector2(tsc, tsc)
		_title_vbox.position = safe.get_center() - _title_vbox.size * 0.5

	if _title_profile_btn != null:
		_title_profile_btn.anchor_left = 0.0
		_title_profile_btn.anchor_right = 0.0
		_title_profile_btn.anchor_top = 0.0
		_title_profile_btn.anchor_bottom = 0.0
		_title_profile_btn.position = Vector2(safe.end.x - _title_profile_btn.size.x - 12.0, safe.position.y + 10.0)

	if _title_about_btn != null:
		_title_about_btn.anchor_left = 0.0
		_title_about_btn.anchor_right = 0.0
		_title_about_btn.anchor_top = 0.0
		_title_about_btn.anchor_bottom = 0.0
		_title_about_btn.position = Vector2(safe.end.x - _title_about_btn.size.x - 12.0, safe.end.y - _title_about_btn.size.y - 10.0)

	if _title_version_lbl != null:
		_title_version_lbl.anchor_left = 0.0
		_title_version_lbl.anchor_right = 0.0
		_title_version_lbl.anchor_top = 0.0
		_title_version_lbl.anchor_bottom = 0.0
		_title_version_lbl.position = Vector2(safe.position.x + 12.0, safe.end.y - 22.0)

	if _dialogue_box != null:
		var dsc: float = clampf(minf((safe.size.x - 16.0) / maxf(1.0, _dialogue_box.size.x), 1.12), 0.72, 1.12)
		_dialogue_box.anchor_left = 0.0
		_dialogue_box.anchor_right = 0.0
		_dialogue_box.anchor_top = 0.0
		_dialogue_box.anchor_bottom = 0.0
		_dialogue_box.pivot_offset = _dialogue_box.size * 0.5
		_dialogue_box.scale = Vector2(dsc, dsc)
		_dialogue_box.position = Vector2(safe.get_center().x - _dialogue_box.size.x * 0.5, safe.end.y - _dialogue_box.size.y * 0.5 * (1.0 + dsc) - 6.0)

	# Safe-area HUD chrome (top-center timer & top-right pause follow active HUD scale;
	# top-left hud_stats & minimap are positioned/scaled by _apply_hud_layout!)
	var hud_sc: float = clampf(u_sc, 0.95, 1.32)
	if _pvp_timer_box != null:
		_pvp_timer_box.anchor_left = 0.0
		_pvp_timer_box.anchor_right = 0.0
		_pvp_timer_box.anchor_top = 0.0
		_pvp_timer_box.anchor_bottom = 0.0
		_pvp_timer_box.size = Vector2(76.0, 24.0)
		_pvp_timer_box.pivot_offset = _pvp_timer_box.size * 0.5
		_pvp_timer_box.scale = Vector2(hud_sc, hud_sc)
		_pvp_timer_box.position = Vector2(safe.get_center().x - 38.0, safe.position.y + 4.0)
	if _pause_btn != null:
		_pause_btn.anchor_left = 0.0
		_pause_btn.anchor_right = 0.0
		_pause_btn.anchor_top = 0.0
		_pause_btn.anchor_bottom = 0.0
		_pause_btn.custom_minimum_size = Vector2(36.0, 36.0)
		_pause_btn.size = Vector2(36.0, 36.0)
		var mm_rect: Rect2 = _get_layout_rect("minimap")
		var pb_x: float = mm_rect.position.x - 42.0
		if pb_x < safe.get_center().x + 48.0:
			pb_x = clampf(mm_rect.get_center().x - 18.0, safe.position.x + 4.0, safe.end.x - 40.0)
			_pause_btn.position = Vector2(pb_x, minf(safe.end.y - 40.0, mm_rect.end.y + 6.0))
		else:
			_pause_btn.position = Vector2(pb_x, safe.position.y + 4.0)

	if _layout_bar != null:
		var bar_h: float = 148.0 if (_layout_zoom_row != null and _layout_zoom_row.visible) else 118.0
		_layout_bar.size = Vector2(508.0, bar_h)
		var lsc: float = clampf(minf((safe.size.x - 16.0) / 508.0, 1.06), 0.72, 1.06)
		_layout_bar.anchor_left = 0.0
		_layout_bar.anchor_right = 0.0
		_layout_bar.anchor_top = 0.0
		_layout_bar.anchor_bottom = 0.0
		_layout_bar.pivot_offset = Vector2(254.0, 0.0)
		_layout_bar.scale = Vector2(lsc, lsc)
		_layout_bar.position = Vector2(safe.get_center().x - 254.0, safe.position.y + 4.0)

func _pop_open(panel: Control) -> void:
	if panel == null:
		return
	var target_sc: float = _get_modal_target_scale(panel)
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(target_sc * 0.95, target_sc * 0.95)
	panel.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2(target_sc, target_sc), 0.14)
	tw.parallel().tween_property(panel, "modulate:a", 1.0, 0.14)

func _make_rect_panel(bg: Color, border: Color, border_w: int = 2) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	sb.anti_aliasing = false
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func is_options_open() -> bool:
	return _options_open

func is_waiting_for_rebind() -> bool:
	return _waiting_rebind_action != ""

func close_all_modals() -> void:
	hide_dialogue()
	close_options()
	close_layout_editor()
	if _mp_root != null:
		_mp_root.visible = false
	if _lobby_root != null:
		_lobby_root.visible = false
	if _custom_root != null:
		_custom_root.visible = false
	if _about_root != null:
		_about_root.visible = false
	NetworkManager.stop_discovery()
	_arrow_placed = false

func open_options(tab: String = "") -> void:
	if tab != "":
		_active_opt_tab = tab
	_options_open = true
	_options_root.visible = true
	if _is_android_ui():
		get_tree().quit_on_go_back = false
	_rebuild_options_tab()
	_pop_open(_options_box)
	AudioManager.play_sfx("select-a", -5.0)

func close_options() -> void:
	if _options_open:
		SettingsManager.flush_pending_save()
		if _is_android_ui():
			# Deferred so the Back press that closed Options cannot also quit.
			get_tree().set_deferred("quit_on_go_back", true)
	_options_open = false
	_waiting_rebind_action = ""
	if _rebind_banner != null:
		_rebind_banner.visible = false
	if _options_root != null:
		_options_root.visible = false
	_arrow_placed = false

func open_lobby() -> void:
	if _mp_root != null:
		_mp_root.visible = false
	if _lobby_root != null:
		_lobby_root.visible = true
		var l_sc: float = _get_modal_target_scale(_lobby_box)
		_lobby_box.scale = Vector2(l_sc, l_sc)
		_lobby_box.modulate.a = 1.0
	_refresh_lobby()

func open_customizer(after_action: String = "") -> void:
	_custom_after_action = after_action
	_draft_hero = GameState.selected_hero
	_draft_color_idx = GameState.player_color_idx
	_custom_name_edit.text = GameState.player_name
	_custom_err_label.text = ""
	_custom_root.visible = true
	_refresh_customizer_preview()
	_pop_open(_custom_box)
	AudioManager.play_sfx("select-a", -5.0)

func pulse_reticle(recoil_strength: float) -> void:
	_reticle_recoil = minf(1.4, _reticle_recoil + recoil_strength * 0.75)
	_reticle_fire_flash = 0.09

func _on_weapon_changed(wid: String) -> void:
	_cur_aim_wid = wid
	if _crosshair != null:
		_crosshair.texture = AssetCatalog.get_aim_icon_tex(wid, false)

func _on_slot_warning(slot_idx: int, msg: String) -> void:
	_slot_warn_idx = slot_idx
	_slot_warn_timer = 2.4
	if _slot_warn_label != null:
		_slot_warn_label.text = "! %s" % msg.to_upper()
	if _slot_warn_box != null:
		_slot_warn_box.visible = true
	refresh()

func _on_slot_warning_cleared() -> void:
	_slot_warn_idx = -1
	_slot_warn_timer = 0.0
	if _slot_warn_box != null:
		_slot_warn_box.visible = false

func _on_pvp_kill_feed(txt: String, col: Color) -> void:
	if _kill_feed_label != null:
		_kill_feed_label.text = txt
		_kill_feed_label.add_theme_color_override("font_color", col)
		_kill_feed_timer = 3.2

func _on_pvp_timer_updated(seconds_left: float) -> void:
	if _pvp_timer_label == null:
		return
	var s: int = maxi(0, int(ceilf(seconds_left)))
	var clock: String = "%02d:%02d" % [floori(float(s) / 60.0), s % 60]
	_pvp_timer_label.text = clock
	if s <= 10:
		_pvp_timer_label.add_theme_color_override("font_color", Color("#ff8066"))
	elif s <= 30:
		_pvp_timer_label.add_theme_color_override("font_color", Color("#ffd982"))
	else:
		_pvp_timer_label.add_theme_color_override("font_color", Color("#fff7ec"))

func set_player_screen_pos(sp: Vector2) -> void:
	_player_screen_pos = sp

func play_respawn_fade() -> void:
	if _respawn_fade == null:
		return
	_respawn_fade.color.a = 0.62
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_respawn_fade, "color:a", 0.0, 0.42)

func _on_hit_confirmed(is_kill: bool) -> void:
	if not SettingsManager.show_hit_markers:
		return
	_hit_marker_timer = 0.16 if is_kill else 0.10
	if _hit_marker != null:
		_hit_marker.modulate = Color("#ffd982") if is_kill else Color("#fff7ec")

func _on_damage_flash(strength: float) -> void:
	if _damage_vignette != null:
		_damage_vignette.color.a = maxf(_damage_vignette.color.a, clampf(strength * 0.42, 0.14, 0.45))

func _on_settings_changed() -> void:
	_apply_android_responsive_ui()
	_apply_hud_layout()
	if _options_open and not _in_options_inline_update:
		_rebuild_options_tab()
	_refresh_pause_controls()
	refresh()

func _on_bindings_changed() -> void:
	_refresh_pause_controls()
	if _options_open:
		_rebuild_options_tab()

func _bind_arrow(btn: Button) -> void:
	if _is_android_ui():
		return
	var target: Button = btn
	btn.mouse_entered.connect(func():
		_menu_target_btn = target
	)
	btn.focus_entered.connect(func():
		_menu_target_btn = target
	)

func _build_damage_vignette() -> void:
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.color = Color(0.85, 0.20, 0.16, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_vignette)

	_respawn_fade = ColorRect.new()
	_respawn_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_respawn_fade.color = Color(0.16, 0.14, 0.22, 0.0)
	_respawn_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_respawn_fade)

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Unified customizable top-left HUD group (HP + stamina + PvP player cards)
	_hud_stats_group = Control.new()
	_hud_stats_group.position = Vector2(8, 6)
	_hud_stats_group.size = Vector2(128, 98)
	_hud_stats_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_hud_stats_group)

	var tl := VBoxContainer.new()
	tl.position = Vector2(0, 0)
	tl.add_theme_constant_override("separation", 2)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_stats_group.add_child(tl)
	_hud_tl_box = tl

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 4)
	tl.add_child(hp_row)
	var hp_bg := ColorRect.new()
	hp_bg.color = Color("#382b3e")
	hp_bg.custom_minimum_size = Vector2(92, 9)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color("#dd674c")
	_hp_fill.position = Vector2(1, 1)
	_hp_fill.size = Vector2(90, 7)
	hp_bg.add_child(_hp_fill)
	hp_row.add_child(hp_bg)
	_hp_label = UiTheme.make_label("100%", 8, Color("#fff7ec"))
	hp_row.add_child(_hp_label)

	# Only Stamina / Dash Energy bar beneath HP bar (exact same 92px width, never stretched by VBoxContainer!)
	var st_bg := ColorRect.new()
	st_bg.color = Color("#382b3e")
	st_bg.custom_minimum_size = Vector2(92, 5)
	st_bg.size = Vector2(92, 5)
	st_bg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_stamina_fill = ColorRect.new()
	_stamina_fill.color = Color("#6dd1b8")
	_stamina_fill.position = Vector2(1, 1)
	_stamina_fill.size = Vector2(90, 3)
	st_bg.add_child(_stamina_fill)
	tl.add_child(st_bg)

	# Single-player kills/wave/quest row (hidden in PvP — replaced by animated player cards!)
	_kills_row_sp = HBoxContainer.new()
	_kills_row_sp.add_theme_constant_override("separation", 4)
	var skull_ic := TextureRect.new()
	skull_ic.texture = AssetCatalog.get_ui_icon(AssetCatalog.UI_SKULL_SMALL)
	skull_ic.custom_minimum_size = Vector2(11, 11)
	skull_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kills_row_sp.add_child(skull_ic)
	_kills_label = UiTheme.make_label("0", 8, Color("#fff7ec"))
	_kills_row_sp.add_child(_kills_label)
	tl.add_child(_kills_row_sp)

	_stats_label = UiTheme.make_label("30G · W1/4", 8, Color("#fff7ec"))
	tl.add_child(_stats_label)
	_quest_label = UiTheme.make_label("", 8, Color("#ffd982"))
	tl.add_child(_quest_label)

	# Compact Sorted Animated PvP Player Cards (replaces old left-side score panel!)
	_pvp_cards_root = Control.new()
	_pvp_cards_root.position = Vector2(0, 22)
	_pvp_cards_root.size = Vector2(138, 220)
	_pvp_cards_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pvp_cards_root.visible = false
	_hud_stats_group.add_child(_pvp_cards_root)

	# Top-Center Match Timer (PvP only - clean transparent countdown clock, no background box)
	_pvp_timer_box = Control.new()
	_pvp_timer_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pvp_timer_box.offset_left = -42.0
	_pvp_timer_box.offset_right = 42.0
	_pvp_timer_box.offset_top = 4.0
	_pvp_timer_box.offset_bottom = 26.0
	_pvp_timer_box.visible = false
	_pvp_timer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_pvp_timer_box)

	_pvp_timer_label = UiTheme.make_label("03:00", 11, Color("#fff7ec"))
	_pvp_timer_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pvp_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pvp_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pvp_timer_label.add_theme_constant_override("outline_size", 2)
	_pvp_timer_label.add_theme_color_override("font_outline_color", Color("#2a1e30"))
	_pvp_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pvp_timer_box.add_child(_pvp_timer_label)

	_wave_label = UiTheme.make_label("", 9, Color("#fff7ec"))
	_wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wave_label.position = Vector2(-140, 32)
	_wave_label.size = Vector2(280, 16)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_wave_label)

	_kill_feed_label = UiTheme.make_label("", 8, Color("#ffd982"))
	_kill_feed_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_kill_feed_label.position = Vector2(-160, 48)
	_kill_feed_label.size = Vector2(320, 14)
	_kill_feed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_kill_feed_label)

	_boss_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_CRIMSON.x, AssetCatalog.UI_PANEL_CRIMSON.y)
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.position = Vector2(-95, 8)
	_boss_box.size = Vector2(190, 28)
	_boss_box.visible = false
	_hud_root.add_child(_boss_box)
	_boss_name = UiTheme.make_label("IRONFANG", 8, Color("#ffd982"))
	_boss_name.position = Vector2(8, 3)
	_boss_box.add_child(_boss_name)
	var b_bg := ColorRect.new()
	b_bg.color = Color("#382b3e")
	b_bg.position = Vector2(8, 16)
	b_bg.size = Vector2(174, 6)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color("#ffd982")
	_boss_fill.position = Vector2(1, 1)
	_boss_fill.size = Vector2(172, 4)
	b_bg.add_child(_boss_fill)
	_boss_box.add_child(b_bg)

	# Radar (top-right)
	var radar_bg := TextureRect.new()
	radar_bg.texture = AssetCatalog.make_icon_tex(AssetCatalog.INTERFACE_TEX, 0, 0, 48)
	radar_bg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	radar_bg.position = Vector2(-68, 6)
	radar_bg.size = Vector2(60, 60)
	radar_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_root.add_child(radar_bg)
	_radar_bg = radar_bg

	_radar_canvas = Control.new()
	_radar_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radar_canvas.draw.connect(_draw_radar)
	radar_bg.add_child(_radar_canvas)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.position = Vector2(-102, 8)
	pause_btn.custom_minimum_size = Vector2(28, 28)
	pause_btn.size = Vector2(28, 28)
	UiTheme.style_button(pause_btn, false, 8)
	pause_btn.pressed.connect(func(): emit_signal("pause_toggled"))
	_hud_root.add_child(pause_btn)
	_pause_btn = pause_btn

	# Context Interact Prompt
	_interact_btn = Button.new()
	_interact_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_btn.position = Vector2(-92, -104)
	_interact_btn.custom_minimum_size = Vector2(184, 28)
	_interact_btn.size = Vector2(184, 28)
	_interact_btn.visible = false
	UiTheme.style_button(_interact_btn, true, 8)
	_interact_btn.pressed.connect(func(): emit_signal("interact_pressed"))
	_hud_root.add_child(_interact_btn)

	# Empty / Unavailable Weapon Slot Warning badge directly above hotbar
	_slot_warn_box = _make_rect_panel(Color("#a84336"), Color("#ffd982"), 2)
	_slot_warn_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_slot_warn_box.offset_left = -68.0
	_slot_warn_box.offset_right = 68.0
	_slot_warn_box.offset_top = -76.0
	_slot_warn_box.offset_bottom = -54.0
	_slot_warn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_warn_box.visible = false
	_hud_root.add_child(_slot_warn_box)
	_slot_warn_label = UiTheme.make_label("! EMPTY SLOT", 8, Color("#fff3a1"))
	_slot_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_warn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_slot_warn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_warn_box.add_child(_slot_warn_label)

	# Bottom-Center: Slate-Blue 3-Slot Weapon Hotbar matching reference shape (existing Kenney visual style!)
	# Snug 206x50 container: 3 taller 40x40 square slots + centered right info column with zero wasted width
	_slot_frame = Control.new()
	_slot_frame.size = Vector2(206, 50)
	_slot_frame.pivot_offset = Vector2(103, 25)
	_slot_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_slot_frame)

	_slot_tray = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_BLUE.x, AssetCatalog.UI_PANEL_BLUE.y)
	_slot_tray.position = Vector2(0, 14)
	_slot_tray.size = Vector2(206, 36)
	_slot_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_frame.add_child(_slot_tray)

	_weapon_bar = Control.new()
	_weapon_bar.position = Vector2(0, 0)
	_weapon_bar.size = Vector2(140, 42)
	_weapon_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_frame.add_child(_weapon_bar)

	# Pool the 3 square weapon slot buttons + tilted weapon icons ONCE so refresh() never destroys them mid-tap!
	_weapon_slot_btns.clear()
	_weapon_slot_icons.clear()
	for i in range(3):
		var wb := Button.new()
		wb.position = Vector2(8 + i * 44, 0)
		wb.size = Vector2(40, 40)
		wb.custom_minimum_size = Vector2(40, 40)
		wb.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(wb, i == GameState.active_slot, 7)
		var cap_wi: int = i
		if _is_android_ui():
			wb.button_down.connect(func(): emit_signal("slot_selected", cap_wi))
		else:
			wb.pressed.connect(func(): emit_signal("slot_selected", cap_wi))
		_weapon_bar.add_child(wb)
		_weapon_slot_btns.append(wb)

		var wic := TextureRect.new()
		wic.position = Vector2(3, 3)
		wic.size = Vector2(34, 34)
		wic.pivot_offset = Vector2(17, 17)
		wic.rotation = -0.46
		wic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wb.add_child(wic)
		_weapon_slot_icons.append(wic)

	# Circular reload progress indicator positioned directly on the active weapon slot
	_reload_ring = Control.new()
	_reload_ring.position = Vector2(8, 0)
	_reload_ring.size = Vector2(40, 40)
	_reload_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_ring.visible = false
	_reload_ring.draw.connect(_draw_weapon_reload_ring)
	_slot_frame.add_child(_reload_ring)

	# Snug, perfectly centered right info column: gun name above vertically-centered [icon] + count
	var info_vb := VBoxContainer.new()
	info_vb.position = Vector2(139, 17)
	info_vb.size = Vector2(61, 30)
	info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vb.add_theme_constant_override("separation", 2)
	info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_frame.add_child(info_vb)

	_weapon_name_label = UiTheme.make_label("PISTOL", 7, Color("#fff7ec"))
	_weapon_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_name_label.clip_text = true
	_weapon_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.add_child(_weapon_name_label)

	var ammo_row := HBoxContainer.new()
	ammo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ammo_row.add_theme_constant_override("separation", 3)
	ammo_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.add_child(ammo_row)

	_weapon_ammo_icon = TextureRect.new()
	_weapon_ammo_icon.custom_minimum_size = Vector2(10, 11)
	_weapon_ammo_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weapon_ammo_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_ammo_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_ammo_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weapon_ammo_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(_weapon_ammo_icon)

	_weapon_info_label = UiTheme.make_label("12/96", 7, Color("#ffd982"))
	_weapon_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_info_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_info_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weapon_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(_weapon_info_label)

	# Legacy horizontal bar kept hidden (replaced by circular _reload_ring on selected slot)
	_reload_bg = ColorRect.new()
	_reload_bg.visible = false
	_reload_fill = ColorRect.new()
	_reload_bg.add_child(_reload_fill)
	_slot_frame.add_child(_reload_bg)

const GAME_TITLE := "Sticker Clash"
const GAME_VERSION := "v1.0.0"
const CREATOR_NAME := "Savin"
const CREATOR_EMAIL := "savinshaij19@gmail.com"
const CREATOR_GITHUB := "github.com/savinshaij"

func _build_title() -> void:
	_title_root = Control.new()
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.22, 0.17, 0.24, 0.36)
	_title_root.add_child(shade)

	# Centered Classic title stack
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.position = Vector2(-156, -106)
	vbox.size = Vector2(312, 212)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	_title_root.add_child(vbox)
	_title_vbox = vbox

	var title := UiTheme.make_label(GAME_TITLE.to_upper(), 16, Color("#fff7ec"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var start_btn := Button.new()
	start_btn.text = "START RUN"
	start_btn.custom_minimum_size = Vector2(212, 34)
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(start_btn, true, 10)
	start_btn.pressed.connect(func(): emit_signal("start_requested", GameState.selected_hero))
	vbox.add_child(start_btn)
	_bind_arrow(start_btn)

	var mp_btn := Button.new()
	mp_btn.text = "MULTIPLAYER PVP"
	mp_btn.custom_minimum_size = Vector2(212, 34)
	mp_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(mp_btn, false, 9)
	mp_btn.pressed.connect(func():
		if GameState.get_sanitized_name(GameState.player_name) == "":
			open_customizer("mp")
		else:
			_open_mp_menu()
	)
	vbox.add_child(mp_btn)
	_bind_arrow(mp_btn)

	_map_btn = Button.new()
	_map_btn.custom_minimum_size = Vector2(212, 34)
	_map_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_map_btn, false, 9)
	_map_btn.pressed.connect(func():
		var next_idx: int = (GameState.selected_map_idx + 1) % GameState.MAPS.size()
		emit_signal("map_selected", next_idx)
		AudioManager.play_sfx("select-a", -4.0)
		refresh()
	)
	vbox.add_child(_map_btn)
	_bind_arrow(_map_btn)

	var opt_btn := Button.new()
	opt_btn.text = "OPTIONS"
	opt_btn.custom_minimum_size = Vector2(212, 34)
	opt_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(opt_btn, false, 9)
	opt_btn.pressed.connect(func(): open_options())
	vbox.add_child(opt_btn)
	_bind_arrow(opt_btn)

	# Top-right: Player name & avatar profile button
	_title_profile_btn = Button.new()
	_title_profile_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_title_profile_btn.offset_left = -132.0
	_title_profile_btn.offset_right = -12.0
	_title_profile_btn.offset_top = 10.0
	_title_profile_btn.offset_bottom = 42.0
	_title_profile_btn.size = Vector2(120, 32)
	_title_profile_btn.custom_minimum_size = Vector2(120, 32)
	UiTheme.style_button(_title_profile_btn, false, 8)
	_title_profile_btn.pressed.connect(func(): open_customizer())
	_title_root.add_child(_title_profile_btn)

	# Bottom-left: Thin light normal black version number with NO background box
	_title_version_lbl = UiTheme.make_clean_label(GAME_VERSION, 10, Color(0.0, 0.0, 0.0, 0.9), 200)
	_title_version_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_title_version_lbl.offset_left = 12.0
	_title_version_lbl.offset_right = 140.0
	_title_version_lbl.offset_top = -24.0
	_title_version_lbl.offset_bottom = -8.0
	_title_version_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(_title_version_lbl)

	# Bottom-right: About button
	_title_about_btn = Button.new()
	_title_about_btn.text = "ABOUT"
	_title_about_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_title_about_btn.offset_left = -98.0
	_title_about_btn.offset_right = -12.0
	_title_about_btn.offset_top = -40.0
	_title_about_btn.offset_bottom = -10.0
	_title_about_btn.size = Vector2(86, 30)
	_title_about_btn.custom_minimum_size = Vector2(86, 30)
	UiTheme.style_button(_title_about_btn, false, 8)
	_title_about_btn.pressed.connect(func(): open_about())
	_title_root.add_child(_title_about_btn)

	_title_default_btn = start_btn
	_menu_target_btn = start_btn

func open_about() -> void:
	if _about_hero_icon != null:
		var h: Dictionary = GameState.HEROES.get(GameState.selected_hero, GameState.HEROES["fox"])
		_about_hero_icon.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h["row"]), 24)
		_about_hero_icon.modulate = GameState.get_player_color()
	if _about_root != null:
		_about_root.visible = true
		_pop_open(_about_box)
		AudioManager.play_sfx("select-a", -5.0)

func close_about() -> void:
	if _about_root != null:
		_about_root.visible = false
	_arrow_placed = false

func _build_about_panel() -> void:
	_about_root = Control.new()
	_about_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_about_root.visible = false
	add_child(_about_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.72)
	_about_root.add_child(dim)

	_about_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	_about_box.set_anchors_preset(Control.PRESET_CENTER)
	_about_box.position = Vector2(-220, -129)
	_about_box.size = Vector2(440, 258)
	_about_root.add_child(_about_box)

	var vb := VBoxContainer.new()
	vb.position = Vector2(20, 16)
	vb.size = Vector2(400, 226)
	vb.add_theme_constant_override("separation", 10)
	_about_box.add_child(vb)

	# Header Row: Framed hero icon + Title (in-game font) / Creator & version (normal font)
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 12)
	var avatar_box := _make_rect_panel(Color("#54628d"), Color("#3e2b42"), 2)
	avatar_box.custom_minimum_size = Vector2(52, 52)
	_about_hero_icon = TextureRect.new()
	_about_hero_icon.custom_minimum_size = Vector2(42, 42)
	_about_hero_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_about_hero_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_about_hero_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar_box.add_child(_about_hero_icon)
	hdr_row.add_child(avatar_box)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 2)
	# Only game title and CLOSE button keep the in-game Kenney asset font
	var gname := UiTheme.make_label(GAME_TITLE.to_upper(), 12, Color("#ffd982"))
	title_vb.add_child(gname)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 4)
	var made_lbl := UiTheme.make_clean_label("Made by %s ·" % CREATOR_NAME, 10, Color(1.0, 0.969, 0.925, 0.9), 500)
	sub_row.add_child(made_lbl)
	var ver_lbl := UiTheme.make_clean_label(GAME_VERSION, 10, Color("#6dd1b8"), 500, true)
	sub_row.add_child(ver_lbl)
	title_vb.add_child(sub_row)
	hdr_row.add_child(title_vb)
	vb.add_child(hdr_row)

	var top_div := ColorRect.new()
	top_div.custom_minimum_size = Vector2(0, 2)
	top_div.color = Color(0.243, 0.169, 0.259, 0.55)
	vb.add_child(top_div)

	# Structured info rows matching #4 layout with Character & Name palette (clean normal/mono fonts)
	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 7)
	var info_rows: Array = [
		["Email", CREATOR_EMAIL, Color("#fff7ec"), true],
		["GitHub", CREATOR_GITHUB, Color("#ffd982"), true],
		["Art & Sound", "Kenney Desert Pack (CC0 1.0)", Color("#6dd1b8"), false],
	]
	for idx in range(info_rows.size()):
		var entry: Array = info_rows[idx]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		var kl := UiTheme.make_clean_label(str(entry[0]), 10, Color("#e6ecf9"), 600)
		kl.custom_minimum_size = Vector2(96, 18)
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(kl)
		var vl := UiTheme.make_clean_label(str(entry[1]), 10, entry[2] as Color, 500, bool(entry[3]))
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(vl)
		info_vb.add_child(r)
		if idx < info_rows.size() - 1:
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(0, 1)
			sep.color = Color(0.243, 0.169, 0.259, 0.42)
			info_vb.add_child(sep)
	vb.add_child(info_vb)

	var bot_div := ColorRect.new()
	bot_div.custom_minimum_size = Vector2(0, 2)
	bot_div.color = Color(0.243, 0.169, 0.259, 0.55)
	vb.add_child(bot_div)

	# Footer Row: Normal engine label + primary Crimson Close button (in-game font)
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	var eng_lbl := UiTheme.make_clean_label("Built with Godot 4.8", 9, Color(0.929, 0.945, 0.984, 0.85), 400)
	eng_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eng_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot_row.add_child(eng_lbl)

	var close_b := Button.new()
	close_b.text = "CLOSE"
	close_b.custom_minimum_size = Vector2(114, 32)
	UiTheme.style_button(close_b, true, 9)
	close_b.pressed.connect(func():
		close_about()
		AudioManager.play_sfx("select-a", -5.0)
	)
	foot_row.add_child(close_b)
	vb.add_child(foot_row)

func _build_pause() -> void:
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.visible = false
	add_child(_pause_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.14, 0.10, 0.18, 0.56)
	_pause_root.add_child(dim)

	_pause_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	_pause_box.set_anchors_preset(Control.PRESET_CENTER)
	_pause_box.position = Vector2(-252, -148)
	_pause_box.size = Vector2(504, 296)
	_pause_root.add_child(_pause_box)

	var hdr := UiTheme.make_label("PAUSED", 12, Color("#ffd982"))
	hdr.position = Vector2(16, 12)
	hdr.size = Vector2(472, 18)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_box.add_child(hdr)

	# Generous left & right clearance so dual arrows never overlap panel border or INPUT label!
	var left_vb := VBoxContainer.new()
	left_vb.position = Vector2(30, 44)
	left_vb.size = Vector2(138, 224)
	left_vb.add_theme_constant_override("separation", 10)
	_pause_box.add_child(left_vb)

	var r_btn := Button.new()
	r_btn.text = "RESUME"
	r_btn.custom_minimum_size = Vector2(138, 34)
	UiTheme.style_button(r_btn, true, 9)
	r_btn.pressed.connect(func(): emit_signal("pause_toggled"))
	left_vb.add_child(r_btn)
	_pause_default_btn = r_btn
	_bind_arrow(r_btn)

	var o_btn := Button.new()
	o_btn.text = "OPTIONS"
	o_btn.custom_minimum_size = Vector2(138, 34)
	UiTheme.style_button(o_btn, false, 9)
	o_btn.pressed.connect(func(): open_options())
	left_vb.add_child(o_btn)
	_bind_arrow(o_btn)

	_pause_restart_btn = Button.new()
	_pause_restart_btn.text = "RESTART"
	_pause_restart_btn.custom_minimum_size = Vector2(138, 34)
	UiTheme.style_button(_pause_restart_btn, false, 9)
	_pause_restart_btn.pressed.connect(func(): emit_signal("restart_requested"))
	left_vb.add_child(_pause_restart_btn)
	_bind_arrow(_pause_restart_btn)

	_pause_quit_btn = Button.new()
	_pause_quit_btn.text = "QUIT MATCH"
	_pause_quit_btn.custom_minimum_size = Vector2(138, 34)
	UiTheme.style_button(_pause_quit_btn, false, 9)
	_pause_quit_btn.pressed.connect(func(): emit_signal("quit_match_requested"))
	left_vb.add_child(_pause_quit_btn)
	_bind_arrow(_pause_quit_btn)

	_pause_mode_label = UiTheme.make_label("", 8, Color("#6dd1b8"))
	_pause_mode_label.position = Vector2(198, 40)
	_pause_mode_label.size = Vector2(288, 16)
	_pause_box.add_child(_pause_mode_label)

	var sc := ScrollContainer.new()
	sc.position = Vector2(198, 58)
	sc.size = Vector2(288, 214)
	_pause_box.add_child(sc)
	_pause_sc = sc

	_pause_controls_box = VBoxContainer.new()
	_pause_controls_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_controls_box.add_theme_constant_override("separation", 4)
	sc.add_child(_pause_controls_box)

	# Direct non-scrolling container on Android so taps on CUSTOMIZE LAYOUT fire instantly!
	_pause_android_box = VBoxContainer.new()
	_pause_android_box.position = Vector2(198, 58)
	_pause_android_box.size = Vector2(288, 214)
	_pause_android_box.add_theme_constant_override("separation", 6)
	_pause_android_box.visible = false
	_pause_box.add_child(_pause_android_box)

	_refresh_pause_controls()

func _refresh_pause_controls() -> void:
	if _pause_controls_box == null:
		return
	if _pause_mode_label != null:
		if _is_android_ui():
			_pause_mode_label.text = "TOUCH CONTROLS (ANDROID)"
		else:
			_pause_mode_label.text = "INPUT: %s (CLICK KEY)" % SettingsManager.get_input_mode_label().to_upper()
	if _pause_restart_btn != null:
		_pause_restart_btn.visible = not GameState.is_pvp_mode
	if _pause_quit_btn != null:
		_pause_quit_btn.text = "QUIT MATCH" if GameState.is_pvp_mode else "MAIN MENU"
	for ch in _pause_controls_box.get_children():
		ch.queue_free()
	if _pause_android_box != null:
		for ch2 in _pause_android_box.get_children():
			ch2.queue_free()

	if _is_android_ui():
		if _pause_sc != null:
			_pause_sc.visible = false
		if _pause_android_box != null:
			_pause_android_box.visible = true
			var r_hint: String = "RIGHT STICK: DRAG TO FIRE" if SettingsManager.is_mobile_right_dual_zone() else "RIGHT STICK: AIM & FIRE"
			for line in [
				"LEFT STICK: MOVE",
				r_hint,
				"FIRE BTN: SHOOT",
				"DASH / RLD / DROP / USE",
			]:
				_pause_android_box.add_child(UiTheme.make_label(line, 8, Color("#fff7ec")))
			var lbtn := Button.new()
			lbtn.text = "CUSTOMIZE LAYOUT"
			lbtn.custom_minimum_size = Vector2(0, 38)
			lbtn.focus_mode = Control.FOCUS_NONE
			UiTheme.style_button(lbtn, true, 9)
			lbtn.pressed.connect(func(): open_layout_editor())
			_pause_android_box.add_child(lbtn)
		return

	if _pause_sc != null:
		_pause_sc.visible = true
	if _pause_android_box != null:
		_pause_android_box.visible = false

	if SettingsManager.is_touch_active():
		for line in [
			"LEFT STICK: MOVE",
			"RIGHT STICK: AIM & FIRE",
			"FIRE BTN: SHOOT / AUTO-AIM",
			"DASH: DODGE ROLL",
			"USE: PICKUP / SWAP",
			"RLD: REFILL MAG",
			"DROP: TOSS WEAPON",
		]:
			_pause_controls_box.add_child(UiTheme.make_label(line, 8, Color("#fff7ec")))
		return

	for action: String in SettingsManager.REBIND_ACTIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl: Label = UiTheme.make_label(str(SettingsManager.ACTION_LABELS.get(action, action)).to_upper(), 7, Color("#fff7ec"))
		lbl.custom_minimum_size = Vector2(130, 22)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lbl)

		var k_btn := Button.new()
		k_btn.text = SettingsManager.get_binding_label(action).to_upper()
		k_btn.custom_minimum_size = Vector2(116, 22)
		UiTheme.style_button(k_btn, false, 7)
		var cap_act: String = action
		k_btn.pressed.connect(func(): _begin_rebind(cap_act))
		row.add_child(k_btn)
		_pause_controls_box.add_child(row)

func _build_options() -> void:
	_options_root = Control.new()
	_options_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_root.visible = false
	add_child(_options_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.65)
	_options_root.add_child(dim)

	_options_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	_options_box.set_anchors_preset(Control.PRESET_CENTER)
	_options_box.position = Vector2(-252, -152)
	_options_box.size = Vector2(504, 304)
	_options_root.add_child(_options_box)

	var hdr := UiTheme.make_label("OPTIONS", 11, Color("#ffd982"))
	hdr.position = Vector2(18, 12)
	hdr.size = Vector2(360, 20)
	_options_box.add_child(hdr)

	var close_btn := Button.new()
	close_btn.text = "DONE"
	close_btn.position = Vector2(406, 6)
	close_btn.custom_minimum_size = Vector2(82, 34)
	close_btn.size = Vector2(82, 34)
	UiTheme.style_button(close_btn, true, 9)
	if _is_android_ui():
		close_btn.position.y = 3.0
		close_btn.custom_minimum_size.y = 43.0
		close_btn.size.y = 43.0
	close_btn.pressed.connect(close_options)
	_options_box.add_child(close_btn)

	var tab_row := HBoxContainer.new()
	tab_row.position = Vector2(16, 44)
	tab_row.size = Vector2(472, 34)
	tab_row.add_theme_constant_override("separation", 6)
	_options_box.add_child(tab_row)
	if _is_android_ui():
		tab_row.position.y = 48.0
		tab_row.size.y = 44.0
	for tab_id in ["input", "display", "audio", "game"]:
		var tb := Button.new()
		tb.text = str(tab_id).to_upper()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 44 if _is_android_ui() else 34)
		var cap_tab: String = str(tab_id)
		tb.pressed.connect(func():
			_active_opt_tab = cap_tab
			_rebuild_options_tab()
			AudioManager.play_sfx("select-a", -5.0)
		)
		tab_row.add_child(tb)
		_opt_tab_buttons[tab_id] = tb

	if _is_android_ui():
		# Android: mount options directly (no ScrollContainer) so every button & slider responds on instant tap/drag!
		_opt_content = VBoxContainer.new()
		_opt_content.position = Vector2(16, 96)
		_opt_content.size = Vector2(472, 200)
		_opt_content.add_theme_constant_override("separation", 4)
		_options_box.add_child(_opt_content)
	else:
		var sc := ScrollContainer.new()
		sc.position = Vector2(16, 84)
		sc.size = Vector2(472, 204)
		_options_box.add_child(sc)

		_opt_content = VBoxContainer.new()
		_opt_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_opt_content.add_theme_constant_override("separation", 6)
		sc.add_child(_opt_content)

func _rebuild_options_tab() -> void:
	if _opt_content == null:
		return
	for k in _opt_tab_buttons.keys():
		UiTheme.style_button(_opt_tab_buttons[k] as Button, str(k) == _active_opt_tab, 8)
	for ch in _opt_content.get_children():
		ch.queue_free()

	match _active_opt_tab:
		"input": _populate_input_options()
		"display": _populate_display_options()
		"audio": _populate_audio_options()
		"game": _populate_game_options()

func _new_slider() -> HSlider:
	if _is_android_ui():
		return TouchSlider.new()
	return HSlider.new()

func _make_touch_slider_friendly(sl: HSlider) -> void:
	if not _is_android_ui():
		return
	sl.custom_minimum_size.y = maxf(30.0, sl.custom_minimum_size.y)
	sl.scrollable = false
	sl.focus_mode = Control.FOCUS_NONE
	sl.mouse_filter = Control.MOUSE_FILTER_STOP
	sl.drag_ended.connect(func(_changed: bool): SettingsManager.save_settings_deferred(0.05))
	# Thicker pixel-crisp track & larger thumb-friendly square knob on Android
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#382b3e")
	bg.border_color = Color("#715c7e")
	bg.border_width_left = 1
	bg.border_width_right = 1
	bg.border_width_top = 1
	bg.border_width_bottom = 1
	bg.content_margin_top = 5
	bg.content_margin_bottom = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ffd982")
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	sl.add_theme_stylebox_override("slider", bg)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob_img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
	knob_img.fill(Color("#47324b"))
	for yy in range(2, 20):
		for xx in range(2, 14):
			knob_img.set_pixel(xx, yy, Color("#fff7ec") if yy < 11 else Color("#ffd982"))
	var knob_tex := ImageTexture.create_from_image(knob_img)
	sl.add_theme_icon_override("grabber", knob_tex)
	sl.add_theme_icon_override("grabber_highlight", knob_tex)
	sl.add_theme_icon_override("grabber_disabled", knob_tex)

func _connect_confirmed(btn: Button, action: Callable) -> void:
	btn.pressed.connect(_on_confirmable_pressed.bind(btn, action))
	btn.visibility_changed.connect(_disarm_button.bind(btn))

func _on_confirmable_pressed(btn: Button, action: Callable) -> void:
	if not _is_android_ui():
		action.call()
		return
	var now_ms: int = Time.get_ticks_msec()
	if btn.has_meta("armed_ms"):
		# An accidental double tap must not count as confirmation.
		if now_ms - int(btn.get_meta("armed_ms")) >= 350:
			_disarm_button(btn)
			action.call()
		return
	btn.set_meta("armed_ms", now_ms)
	btn.set_meta("idle_text", btn.text)
	btn.text = "SURE?"
	var tw: Tween = btn.create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(_disarm_button.bind(btn))
	btn.set_meta("disarm_tween", tw)

func _disarm_button(btn: Button) -> void:
	if not btn.has_meta("armed_ms"):
		return
	(btn.get_meta("disarm_tween") as Tween).kill()
	btn.text = str(btn.get_meta("idle_text"))
	btn.remove_meta("armed_ms")

func _add_slider_row(label_text: String, min_v: float, max_v: float, step_v: float, cur_v: float, fmt_suffix: String, on_change: Callable, on_drag_end: Callable = Callable()) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lbl: Label = UiTheme.make_label(label_text, 8, Color("#fff7ec"))
	lbl.custom_minimum_size = Vector2(156, _opt_row_h if _is_android_ui() else 22.0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var sl: HSlider = _new_slider()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = cur_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(170, _opt_row_h if _is_android_ui() else 20.0)
	_make_touch_slider_friendly(sl)
	row.add_child(sl)
	var val_lbl: Label = UiTheme.make_label(fmt_suffix, 8, Color("#ffd982"))
	val_lbl.custom_minimum_size = Vector2(64, _opt_row_h if _is_android_ui() else 22.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(val_lbl)
	sl.value_changed.connect(func(v: float): on_change.call(v, val_lbl))
	if on_drag_end.is_valid():
		sl.drag_ended.connect(func(_changed: bool): on_drag_end.call())
	_opt_content.add_child(row)

func _add_toggle_row(label_text: String, state: bool, on_toggle: Callable, get_state: Callable = Callable(), row_h_override: float = -1.0) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rh: float = row_h_override if row_h_override > 0.0 else (_opt_row_h if _is_android_ui() else 34.0)
	var lbl: Label = UiTheme.make_label(label_text, 8, Color("#fff7ec"))
	lbl.custom_minimum_size = Vector2(260, rh)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	var b := Button.new()
	b.text = "ON" if state else "OFF"
	b.custom_minimum_size = Vector2(108 if _is_android_ui() else 92, rh)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	if _is_android_ui():
		b.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(b, state, 8)
	b.pressed.connect(func():
		var now_ms: int = Time.get_ticks_msec()
		var last_ms: int = int(_opt_btn_last_ms.get(label_text, -1000))
		if not _is_android_ui() and now_ms - last_ms < 120:
			return
		_opt_btn_last_ms[label_text] = now_ms
		_in_options_inline_update = true
		on_toggle.call()
		_in_options_inline_update = false
		if get_state.is_valid() and is_instance_valid(b):
			var ns: bool = bool(get_state.call())
			b.text = "ON" if ns else "OFF"
			UiTheme.style_button(b, ns, 8)
		AudioManager.play_sfx("select-a", -5.0)
	)
	row.add_child(b)
	_opt_content.add_child(row)
	return b

func _add_mobile_choice_row(label_text: String, choices: Array, active_id: String, on_pick: Callable, row_h: float = 26.0) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl: Label = UiTheme.make_label(label_text, 7, Color("#fff7ec"))
	lbl.custom_minimum_size = Vector2(128, row_h)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	var btns: Dictionary = {}
	for pair in choices:
		var cid: String = str(pair[0])
		var b := Button.new()
		b.text = str(pair[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, row_h)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		UiTheme.style_button(b, active_id == cid, 7)
		b.pressed.connect(func():
			var now_ms: int = Time.get_ticks_msec()
			var key: String = label_text + ":" + cid
			var last_ms: int = int(_opt_btn_last_ms.get(key, -1000))
			if not _is_android_ui() and now_ms - last_ms < 120:
				return
			_opt_btn_last_ms[key] = now_ms
			_in_options_inline_update = true
			on_pick.call(cid)
			_in_options_inline_update = false
			for bk in btns.keys():
				var bt: Button = btns[bk] as Button
				if is_instance_valid(bt):
					UiTheme.style_button(bt, str(bk) == cid, 7)
			AudioManager.play_sfx("select-a", -5.0)
		)
		row.add_child(b)
		btns[cid] = b
	_opt_content.add_child(row)
	return btns

func _populate_input_options() -> void:
	if _is_android_ui():
		_opt_content.add_child(UiTheme.make_label("MOBILE CONTROLS", 8, Color("#6dd1b8")))

		# Unified Control Mode preset (switches both Left & Right sticks together in-place without rebuilding!)
		var preset: String = "new" if SettingsManager.mobile_right_joy_mode == "dual_zone" else "classic"
		var sl_row := HBoxContainer.new()
		sl_row.add_theme_constant_override("separation", 6)
		sl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl_row.visible = (preset == "new")

		_add_mobile_choice_row("CONTROL MODE", [["classic", "CLASSIC"], ["new", "NEW"]], preset, func(pid: String):
			_aim_zone_firing = false
			SettingsManager.set_mobile_control_preset(pid)
			if is_instance_valid(sl_row):
				sl_row.visible = (pid == "new")
			if _aim_joy_view != null:
				_aim_joy_view.queue_redraw()
		, _opt_row_h)

		# Configurable firing threshold (shown only when New mode is active)
		var t_pct: int = int(round(SettingsManager.mobile_fire_threshold * 100.0))
		var sl_lbl: Label = UiTheme.make_label("FIRE ZONE", 7, Color("#fff7ec"))
		sl_lbl.custom_minimum_size = Vector2(128, _opt_row_h)
		sl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl_row.add_child(sl_lbl)
		var sl: HSlider = _new_slider()
		sl.min_value = 0.45
		sl.max_value = 0.92
		sl.step = 0.01
		sl.value = SettingsManager.mobile_fire_threshold
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size = Vector2(140, _opt_row_h)
		_make_touch_slider_friendly(sl)
		sl_row.add_child(sl)
		var val_lbl: Label = UiTheme.make_label("%d%%" % t_pct, 7, Color("#ffd982"))
		val_lbl.custom_minimum_size = Vector2(44, _opt_row_h)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl_row.add_child(val_lbl)
		sl.value_changed.connect(func(v: float):
			SettingsManager.set_mobile_fire_threshold(v)
			val_lbl.text = "%d%%" % int(round(v * 100.0))
			if _aim_joy_view != null:
				_aim_joy_view.queue_redraw()
		)
		_opt_content.add_child(sl_row)

		# Layout Editor & Reset action row
		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		var layout_btn_a := Button.new()
		layout_btn_a.text = "CUSTOMIZE LAYOUT"
		layout_btn_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		layout_btn_a.custom_minimum_size = Vector2(0, _opt_row_h)
		layout_btn_a.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(layout_btn_a, true, 8)
		layout_btn_a.pressed.connect(func():
			close_options()
			open_layout_editor()
		)
		act_row.add_child(layout_btn_a)

		var rst_a := Button.new()
		rst_a.text = "RESET LAYOUT"
		rst_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rst_a.custom_minimum_size = Vector2(0, _opt_row_h)
		rst_a.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(rst_a, false, 8)
		_connect_confirmed(rst_a, func():
			SettingsManager.reset_layout_to_default()
			_apply_android_responsive_ui()
			AudioManager.play_sfx("select-a", -4.0)
		)
		act_row.add_child(rst_a)
		_opt_content.add_child(act_row)
		return

	_opt_content.add_child(UiTheme.make_label("ACTIVE: %s" % SettingsManager.get_input_mode_label().to_upper(), 8, Color("#6dd1b8")))
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	for m_pair in [["auto", "AUTO"], ["keyboard", "KB+MOUSE"], ["touch", "TOUCH"]]:
		var m_id: String = str(m_pair[0])
		var b := Button.new()
		b.text = str(m_pair[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		UiTheme.style_button(b, SettingsManager.input_mode == m_id, 8)
		b.pressed.connect(func():
			SettingsManager.set_input_mode(m_id)
			AudioManager.play_sfx("select-a", -5.0)
		)
		mode_row.add_child(b)
	_opt_content.add_child(mode_row)

	_add_slider_row("MOUSE SENS", 0.4, 2.0, 0.1, SettingsManager.mouse_sensitivity, "%.1fX" % SettingsManager.mouse_sensitivity, func(v: float, vl: Label):
		SettingsManager.mouse_sensitivity = v
		vl.text = "%.1fX" % v
		SettingsManager.save_settings()
	)

	var layout_btn := Button.new()
	layout_btn.text = "CUSTOMIZE CONTROLS & LAYOUT"
	layout_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(layout_btn, true, 8)
	layout_btn.pressed.connect(func():
		close_options()
		open_layout_editor()
	)
	_opt_content.add_child(layout_btn)

	var reset_row := HBoxContainer.new()
	reset_row.add_child(UiTheme.make_label("KEY BINDINGS:", 8, Color("#ffd982")))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_row.add_child(spacer)
	var rst_btn := Button.new()
	rst_btn.text = "RESET DEFAULTS"
	rst_btn.custom_minimum_size = Vector2(138, 26)
	UiTheme.style_button(rst_btn, false, 7)
	rst_btn.pressed.connect(func():
		SettingsManager.reset_controls_to_default()
		AudioManager.play_sfx("select-a", -4.0)
	)
	reset_row.add_child(rst_btn)
	_opt_content.add_child(reset_row)

	for action: String in SettingsManager.REBIND_ACTIONS:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		var l: Label = UiTheme.make_label(str(SettingsManager.ACTION_LABELS.get(action, action)).to_upper(), 7, Color("#fff7ec"))
		l.custom_minimum_size = Vector2(180, 24)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(l)
		var kb := Button.new()
		kb.text = SettingsManager.get_binding_label(action).to_upper()
		kb.custom_minimum_size = Vector2(146, 24)
		UiTheme.style_button(kb, false, 7)
		var cap_act: String = action
		kb.pressed.connect(func(): _begin_rebind(cap_act))
		r.add_child(kb)
		_opt_content.add_child(r)

func _populate_display_options() -> void:
	if _is_android_ui():
		_add_slider_row("CAMERA ZOOM", 1.0, 2.4, 0.05, SettingsManager.android_camera_zoom, "%.2fX" % SettingsManager.android_camera_zoom, func(v: float, vl: Label):
			vl.text = "%.2fX" % v
			SettingsManager.set_android_camera_zoom(v)
		)

		_add_slider_row("UI SCALE", 0.85, 1.40, 0.05, SettingsManager.android_ui_scale, "%d%%" % int(round(SettingsManager.android_ui_scale * 100.0)), func(v: float, vl: Label):
			SettingsManager.android_ui_scale = v
			vl.text = "%d%%" % int(round(v * 100.0))
			SettingsManager.save_settings_deferred()
		, func():
			# Apply new scale to Options window only AFTER finger lifts so it never jumps mid-drag!
			_apply_android_responsive_ui()
			_apply_hud_layout()
			SettingsManager.save_settings()
		)

		var rst_ad := Button.new()
		rst_ad.text = "RESTORE DISPLAY DEFAULTS"
		rst_ad.custom_minimum_size = Vector2(0, _opt_row_h)
		rst_ad.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(rst_ad, false, 8)
		_connect_confirmed(rst_ad, func():
			SettingsManager.reset_display_to_default()
			_apply_android_responsive_ui()
			_apply_hud_layout()
			AudioManager.play_sfx("select-a", -4.0)
		)
		_opt_content.add_child(rst_ad)
		return

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 8)
	var rl: Label = UiTheme.make_label("RESOLUTION", 8, Color("#fff7ec"))
	rl.custom_minimum_size = Vector2(140, 34)
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	res_row.add_child(rl)
	var cur_res: Vector2i = SettingsManager.RESOLUTIONS[clampi(SettingsManager.resolution_idx, 0, SettingsManager.RESOLUTIONS.size() - 1)]
	var rb := Button.new()
	rb.text = "%dX%d" % [cur_res.x, cur_res.y]
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rb.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(rb, false, 8)
	rb.pressed.connect(func():
		SettingsManager.resolution_idx = (SettingsManager.resolution_idx + 1) % SettingsManager.RESOLUTIONS.size()
		SettingsManager.apply_display()
		SettingsManager.save_settings()
		_rebuild_options_tab()
	)
	res_row.add_child(rb)
	_opt_content.add_child(res_row)

	_add_toggle_row("FULLSCREEN", SettingsManager.fullscreen, func():
		SettingsManager.fullscreen = not SettingsManager.fullscreen
		SettingsManager.apply_display()
		SettingsManager.save_settings()
		_rebuild_options_tab()
	)

	_add_slider_row("CAMERA ZOOM", 0.75, 1.8, 0.05, SettingsManager.camera_zoom, "%.2fX" % SettingsManager.camera_zoom, func(v: float, vl: Label):
		vl.text = "%.2fX" % v
		SettingsManager.set_camera_zoom(v)
	)

	_add_slider_row("UI SCALE", 0.8, 1.35, 0.05, SettingsManager.ui_scale, "%d%%" % int(round(SettingsManager.ui_scale * 100.0)), func(v: float, vl: Label):
		SettingsManager.ui_scale = v
		vl.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.apply_display()
		SettingsManager.save_settings()
	)

	var rst := Button.new()
	rst.text = "RESTORE DISPLAY DEFAULTS"
	rst.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(rst, false, 8)
	rst.pressed.connect(func():
		SettingsManager.reset_display_to_default()
		AudioManager.play_sfx("select-a", -4.0)
	)
	_opt_content.add_child(rst)

func _populate_audio_options() -> void:
	_add_toggle_row("MUTE ALL", SettingsManager.muted, func():
		SettingsManager.muted = not SettingsManager.muted
		if not SettingsManager.muted and SettingsManager.master_volume <= 0.01:
			SettingsManager.master_volume = 0.85
		SettingsManager.apply_audio()
		SettingsManager.save_settings()
	, func(): return SettingsManager.muted)
	_add_slider_row("MASTER VOL", 0.0, 1.0, 0.05, SettingsManager.master_volume, "%d%%" % int(round(SettingsManager.master_volume * 100.0)), func(v: float, vl: Label):
		SettingsManager.master_volume = v
		vl.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.apply_audio()
		SettingsManager.save_settings_deferred()
	)
	_add_slider_row("SFX VOL", 0.0, 1.0, 0.05, SettingsManager.sfx_volume, "%d%%" % int(round(SettingsManager.sfx_volume * 100.0)), func(v: float, vl: Label):
		SettingsManager.sfx_volume = v
		vl.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.apply_audio()
		SettingsManager.save_settings_deferred()
	, func():
		AudioManager.play_sfx("select-a", -6.0)
		SettingsManager.save_settings()
	)
	_add_slider_row("MUSIC VOL", 0.0, 1.0, 0.05, SettingsManager.music_volume, "%d%%" % int(round(SettingsManager.music_volume * 100.0)), func(v: float, vl: Label):
		SettingsManager.music_volume = v
		vl.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.apply_audio()
		SettingsManager.save_settings_deferred()
	)

func _populate_game_options() -> void:
	_add_toggle_row("VIBRATION (MOBILE)", SettingsManager.vibration_enabled, func():
		SettingsManager.vibration_enabled = not SettingsManager.vibration_enabled
		SettingsManager.save_settings()
		if SettingsManager.vibration_enabled:
			SettingsManager.vibrate(30)
	, func(): return SettingsManager.vibration_enabled)
	_add_slider_row("SCREEN SHAKE", 0.0, 1.0, 0.05, SettingsManager.screen_shake, "%d%%" % int(round(SettingsManager.screen_shake * 100.0)), func(v: float, vl: Label):
		SettingsManager.screen_shake = v
		vl.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.save_settings_deferred()
	)
	_add_toggle_row("DAMAGE NUMBERS", SettingsManager.show_damage_numbers, func():
		SettingsManager.show_damage_numbers = not SettingsManager.show_damage_numbers
		SettingsManager.save_settings()
	, func(): return SettingsManager.show_damage_numbers)
	_add_toggle_row("AUTO RELOAD", SettingsManager.auto_reload, func():
		SettingsManager.auto_reload = not SettingsManager.auto_reload
		SettingsManager.save_settings()
	, func(): return SettingsManager.auto_reload)
	_add_toggle_row("SNIPER LASER SIGHT", SettingsManager.show_laser_sight, func():
		SettingsManager.show_laser_sight = not SettingsManager.show_laser_sight
		SettingsManager.save_settings()
	, func(): return SettingsManager.show_laser_sight)
	_add_toggle_row("HIT MARKERS", SettingsManager.show_hit_markers, func():
		SettingsManager.show_hit_markers = not SettingsManager.show_hit_markers
		SettingsManager.save_settings()
	, func(): return SettingsManager.show_hit_markers)
	if _is_android_ui():
		_arrange_toggles_in_columns()

func _arrange_toggles_in_columns() -> void:
	# Six full-height rows do not fit, so the five toggles share two columns.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	for row in _opt_content.get_children():
		if row.is_queued_for_deletion() or not (row.get_child_count() == 2 and row.get_child(1) is Button):
			continue
		(row.get_child(0) as Control).custom_minimum_size.x = 136.0
		(row.get_child(1) as Control).custom_minimum_size.x = 84.0
		_opt_content.remove_child(row)
		grid.add_child(row)
	_opt_content.add_child(grid)

# ---------------------------------------------------------------------------
# Strict PvP LAN Multiplayer Panel (NO Solo, NO Co-op PvE!) + Room Discovery
# ---------------------------------------------------------------------------
func _open_mp_menu() -> void:
	_mp_root.visible = true
	_lobby_root.visible = false
	_refresh_mp_status()
	NetworkManager.start_discovery()
	_refresh_rooms_list()
	_pop_open(_mp_box)
	AudioManager.play_sfx("select-a", -4.0)

func _build_multiplayer_panel() -> void:
	_mp_root = Control.new()
	_mp_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_root.visible = false
	add_child(_mp_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.62)
	_mp_root.add_child(dim)

	_mp_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	_mp_box.set_anchors_preset(Control.PRESET_CENTER)
	_mp_box.position = Vector2(-234, -158)
	_mp_box.size = Vector2(468, 316)
	_mp_root.add_child(_mp_box)

	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 14)
	vb.size = Vector2(432, 288)
	vb.add_theme_constant_override("separation", 6)
	_mp_box.add_child(vb)

	var title := UiTheme.make_label("LAN PVP MULTIPLAYER (2-12)", 11, Color("#ffd982"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	_mp_status_label = UiTheme.make_label("SAME WI-FI OR HOTSPOT", 8, Color("#6dd1b8"))
	_mp_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_mp_status_label)

	var top_btns := HBoxContainer.new()
	top_btns.add_theme_constant_override("separation", 10)
	var host_b := Button.new()
	host_b.text = "HOST ROOM"
	host_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(host_b, true, 9)
	host_b.pressed.connect(func():
		if GameState.get_sanitized_name(GameState.player_name) == "":
			open_customizer("host")
			return
		if NetworkManager.host_game():
			GameState.phase = "LOBBY"
			open_lobby()
	)
	top_btns.add_child(host_b)

	var char_b := Button.new()
	char_b.text = "CHARACTER"
	char_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(char_b, false, 9)
	char_b.pressed.connect(func(): open_customizer())
	top_btns.add_child(char_b)
	vb.add_child(top_btns)

	# Discovered LAN rooms list
	var rooms_hdr := HBoxContainer.new()
	rooms_hdr.add_theme_constant_override("separation", 8)
	var rhl := UiTheme.make_label("LAN ROOMS:", 8, Color("#ffd982"))
	rhl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rooms_hdr.add_child(rhl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_hdr.add_child(sp)
	var ref_b := Button.new()
	ref_b.text = "SCAN"
	ref_b.custom_minimum_size = Vector2(82, 34)
	UiTheme.style_button(ref_b, false, 8)
	ref_b.pressed.connect(func():
		NetworkManager.send_discovery_probe()
		AudioManager.play_sfx("select-a", -6.0)
	)
	rooms_hdr.add_child(ref_b)
	vb.add_child(rooms_hdr)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 72)
	vb.add_child(sc)
	_mp_rooms_box = VBoxContainer.new()
	_mp_rooms_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_rooms_box.add_theme_constant_override("separation", 6)
	sc.add_child(_mp_rooms_box)

	# Manual Host IP Entry
	vb.add_child(UiTheme.make_label("OR ENTER HOST IP:", 8, Color("#fff7ec")))
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	_mp_ip_edit = LineEdit.new()
	_mp_ip_edit.text = "127.0.0.1"
	_mp_ip_edit.placeholder_text = "192.168.X.X"
	_mp_ip_edit.custom_minimum_size = Vector2(0, 34)
	_mp_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f: FontFile = UiTheme.get_font()
	if f != null:
		_mp_ip_edit.add_theme_font_override("font", f)
	_mp_ip_edit.add_theme_font_size_override("font_size", 9)
	join_row.add_child(_mp_ip_edit)
	var join_b := Button.new()
	join_b.text = "JOIN IP"
	join_b.custom_minimum_size = Vector2(114, 34)
	UiTheme.style_button(join_b, false, 9)
	join_b.pressed.connect(func():
		if NetworkManager.join_game(_mp_ip_edit.text):
			_mp_status_label.text = "CONNECTING..."
	)
	join_row.add_child(join_b)
	vb.add_child(join_row)

	var close_b := Button.new()
	close_b.text = "BACK"
	close_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(close_b, false, 9)
	close_b.pressed.connect(func():
		NetworkManager.stop_discovery()
		_mp_root.visible = false
	)
	vb.add_child(close_b)

func _refresh_mp_status() -> void:
	if _mp_status_label != null:
		_mp_status_label.text = NetworkManager.status_text.to_upper()
	if NetworkManager.in_lobby and GameState.phase != "PLAYING" and GameState.phase != "PAUSED" and GameState.phase != "PVP_END":
		GameState.phase = "LOBBY"
		if _lobby_root != null and not _lobby_root.visible:
			open_lobby()

func _refresh_rooms_list() -> void:
	if _mp_rooms_box == null:
		return
	for ch in _mp_rooms_box.get_children():
		ch.queue_free()
	if NetworkManager.discovered_rooms.is_empty():
		_mp_rooms_box.add_child(UiTheme.make_label("SEARCHING LOCAL WI-FI / HOTSPOT...", 7, Color("#c3c6e9")))
		return
	for key in NetworkManager.discovered_rooms.keys():
		var r: Dictionary = NetworkManager.discovered_rooms[key]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var map_n: String = str(GameState.MAPS[clampi(int(r["map_idx"]), 0, GameState.MAPS.size() - 1)]["name"]).to_upper()
		var mode_s: String = "TIME" if str(r.get("win_mode", "kills")) == "time" else "KILLS"
		var lbl := UiTheme.make_label("%s · %s · %s (%d/%d)" % [str(r["name"]), map_n, mode_s, int(r["players"]), int(r["max_players"])], 7, Color("#fff7ec"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lbl)
		var jb := Button.new()
		jb.text = "JOIN"
		jb.custom_minimum_size = Vector2(78, 34)
		UiTheme.style_button(jb, true, 8)
		var ip_s: String = str(r["ip"])
		var port_i: int = int(r["port"])
		jb.pressed.connect(func():
			NetworkManager.join_game(ip_s, port_i)
		)
		row.add_child(jb)
		_mp_rooms_box.add_child(row)

# ---------------------------------------------------------------------------
# Mini Militia-style Waiting Lobby (2-12 Players + Host-Controlled Settings)
# ---------------------------------------------------------------------------
func _build_lobby_panel() -> void:
	_lobby_root = Control.new()
	_lobby_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_root.visible = false
	add_child(_lobby_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.65)
	_lobby_root.add_child(dim)

	_lobby_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	_lobby_box.set_anchors_preset(Control.PRESET_CENTER)
	_lobby_box.position = Vector2(-276, -168)
	_lobby_box.size = Vector2(552, 336)
	_lobby_root.add_child(_lobby_box)

	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 12)
	vb.size = Vector2(516, 312)
	vb.add_theme_constant_override("separation", 6)
	_lobby_box.add_child(vb)

	_lobby_title_label = UiTheme.make_label("PVP LOBBY", 11, Color("#ffd982"))
	_lobby_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lobby_title_label)

	_lobby_info_label = UiTheme.make_label("IP: 127.0.0.1 : 24567", 8, Color("#6dd1b8"))
	_lobby_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lobby_info_label)

	# Row 1: Map & Win Mode
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	_lobby_map_btn = Button.new()
	_lobby_map_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_map_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(_lobby_map_btn, false, 8)
	_lobby_map_btn.pressed.connect(func():
		if NetworkManager.is_host:
			var nm: int = (NetworkManager.lobby_map_idx + 1) % GameState.MAPS.size()
			NetworkManager.host_set_lobby_options(nm, NetworkManager.lobby_win_mode, NetworkManager.lobby_kill_limit, NetworkManager.lobby_duration_sec, NetworkManager.lobby_drop_freq)
	)
	row1.add_child(_lobby_map_btn)

	_lobby_mode_btn = Button.new()
	_lobby_mode_btn.custom_minimum_size = Vector2(188, 34)
	UiTheme.style_button(_lobby_mode_btn, true, 8)
	_lobby_mode_btn.pressed.connect(func():
		if NetworkManager.is_host:
			var nxt_mode: String = "time" if NetworkManager.lobby_win_mode == "kills" else "kills"
			NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, nxt_mode, NetworkManager.lobby_kill_limit, NetworkManager.lobby_duration_sec, NetworkManager.lobby_drop_freq)
	)
	row1.add_child(_lobby_mode_btn)
	vb.add_child(row1)

	# Row 2A: Kill Limit presets + custom -/+ buttons
	_lobby_kills_row = HBoxContainer.new()
	_lobby_kills_row.add_theme_constant_override("separation", 5)
	_lobby_kills_val = UiTheme.make_label("KILLS: 10", 8, Color("#ffd982"))
	_lobby_kills_val.custom_minimum_size = Vector2(98, 26)
	_lobby_kills_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lobby_kills_row.add_child(_lobby_kills_val)

	var k_minus := Button.new()
	k_minus.text = "-1"
	k_minus.custom_minimum_size = Vector2(40, 26)
	UiTheme.style_button(k_minus, false, 7)
	k_minus.pressed.connect(func():
		if NetworkManager.is_host:
			NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, maxi(1, NetworkManager.lobby_kill_limit - 1), NetworkManager.lobby_duration_sec, NetworkManager.lobby_drop_freq)
	)
	_lobby_kills_row.add_child(k_minus)
	_lobby_custom_controls.append(k_minus)

	for kp in [5, 10, 15, 20]:
		var kb := Button.new()
		kb.text = str(kp)
		kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb.custom_minimum_size = Vector2(0, 26)
		UiTheme.style_button(kb, false, 7)
		var cap_k: int = kp
		kb.pressed.connect(func():
			if NetworkManager.is_host:
				NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, cap_k, NetworkManager.lobby_duration_sec, NetworkManager.lobby_drop_freq)
		)
		_lobby_kills_row.add_child(kb)
		_lobby_kills_presets.append(kb)

	var k_plus := Button.new()
	k_plus.text = "+1"
	k_plus.custom_minimum_size = Vector2(40, 26)
	UiTheme.style_button(k_plus, false, 7)
	k_plus.pressed.connect(func():
		if NetworkManager.is_host:
			NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, mini(99, NetworkManager.lobby_kill_limit + 1), NetworkManager.lobby_duration_sec, NetworkManager.lobby_drop_freq)
	)
	_lobby_kills_row.add_child(k_plus)
	_lobby_custom_controls.append(k_plus)
	vb.add_child(_lobby_kills_row)

	# Row 2B: Match Duration presets + custom -30s / +30s
	_lobby_time_row = HBoxContainer.new()
	_lobby_time_row.add_theme_constant_override("separation", 5)
	_lobby_time_val = UiTheme.make_label("TIME: 03:00", 8, Color("#ffd982"))
	_lobby_time_val.custom_minimum_size = Vector2(98, 26)
	_lobby_time_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lobby_time_row.add_child(_lobby_time_val)

	var t_minus := Button.new()
	t_minus.text = "-30S"
	t_minus.custom_minimum_size = Vector2(48, 26)
	UiTheme.style_button(t_minus, false, 7)
	t_minus.pressed.connect(func():
		if NetworkManager.is_host:
			NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, NetworkManager.lobby_kill_limit, maxi(30, NetworkManager.lobby_duration_sec - 30), NetworkManager.lobby_drop_freq)
	)
	_lobby_time_row.add_child(t_minus)
	_lobby_custom_controls.append(t_minus)

	for tp in [[60, "1M"], [120, "2M"], [180, "3M"], [300, "5M"], [600, "10M"]]:
		var tb := Button.new()
		tb.text = str(tp[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 26)
		UiTheme.style_button(tb, false, 7)
		var cap_t: int = int(tp[0])
		tb.pressed.connect(func():
			if NetworkManager.is_host:
				NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, NetworkManager.lobby_kill_limit, cap_t, NetworkManager.lobby_drop_freq)
		)
		_lobby_time_row.add_child(tb)
		_lobby_time_presets.append(tb)

	var t_plus := Button.new()
	t_plus.text = "+30S"
	t_plus.custom_minimum_size = Vector2(48, 26)
	UiTheme.style_button(t_plus, false, 7)
	t_plus.pressed.connect(func():
		if NetworkManager.is_host:
			NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, NetworkManager.lobby_kill_limit, mini(1800, NetworkManager.lobby_duration_sec + 30), NetworkManager.lobby_drop_freq)
	)
	_lobby_time_row.add_child(t_plus)
	_lobby_custom_controls.append(t_plus)
	vb.add_child(_lobby_time_row)

	# Row 3: Host Item Drop Frequency (Very Low / Medium / High)
	var drop_row := HBoxContainer.new()
	drop_row.add_theme_constant_override("separation", 6)
	var dl := UiTheme.make_label("ITEM DROPS:", 8, Color("#ffd982"))
	dl.custom_minimum_size = Vector2(98, 26)
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	drop_row.add_child(dl)
	for dp in [["very_low", "VERY LOW"], ["medium", "MEDIUM"], ["high", "HIGH"]]:
		var did: String = str(dp[0])
		var db := Button.new()
		db.text = str(dp[1])
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 26)
		UiTheme.style_button(db, false, 7)
		db.pressed.connect(func():
			if NetworkManager.is_host:
				NetworkManager.host_set_lobby_options(NetworkManager.lobby_map_idx, NetworkManager.lobby_win_mode, NetworkManager.lobby_kill_limit, NetworkManager.lobby_duration_sec, did)
		)
		drop_row.add_child(db)
		_lobby_drops_btns[did] = db
	vb.add_child(drop_row)

	# Scrollable player roster (dynamically creates cards only for connected players, up to 12)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 94)
	vb.add_child(sc)
	_lobby_players_box = VBoxContainer.new()
	_lobby_players_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_players_box.add_theme_constant_override("separation", 4)
	sc.add_child(_lobby_players_box)

	_lobby_wait_label = UiTheme.make_label("WAITING FOR HOST TO START...", 8, Color("#ffd982"))
	_lobby_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_lobby_wait_label)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	var edit_b := Button.new()
	edit_b.text = "EDIT HERO"
	edit_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(edit_b, false, 9)
	edit_b.pressed.connect(func(): open_customizer())
	foot.add_child(edit_b)

	var leave_b := Button.new()
	leave_b.text = "LEAVE"
	leave_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(leave_b, false, 9)
	leave_b.pressed.connect(func(): emit_signal("title_requested"))
	foot.add_child(leave_b)

	_lobby_start_btn = Button.new()
	_lobby_start_btn.text = "START MATCH"
	_lobby_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_start_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(_lobby_start_btn, true, 9)
	_lobby_start_btn.pressed.connect(func():
		NetworkManager.host_start_match()
	)
	foot.add_child(_lobby_start_btn)
	vb.add_child(foot)

func _set_btn_active_if_changed(btn: Button, active: bool, font_size: int) -> void:
	if btn == null:
		return
	if btn.has_meta("ui_is_primary") and bool(btn.get_meta("ui_is_primary")) == active:
		return
	UiTheme.style_button(btn, active, font_size)

func _refresh_lobby() -> void:
	if _lobby_root == null:
		return
	var is_h: bool = NetworkManager.is_host
	_lobby_title_label.text = "%s (%d/%d)" % [NetworkManager.room_name.to_upper(), NetworkManager.peer_info.size(), NetworkManager.MAX_CLIENTS + 1]
	var ips: Array[String] = NetworkManager.get_local_ips()
	_lobby_info_label.text = "IP: %s : %d" % [", ".join(ips), NetworkManager.DEFAULT_PORT] if is_h else "CONNECTED · PURE PVP"
	var m_name: String = str(GameState.MAPS[clampi(NetworkManager.lobby_map_idx, 0, GameState.MAPS.size() - 1)]["name"]).to_upper()
	_lobby_map_btn.text = "MAP: %s" % m_name
	_lobby_map_btn.disabled = not is_h

	var is_time: bool = (NetworkManager.lobby_win_mode == "time")
	_lobby_mode_btn.text = "MODE: TIME LIMIT" if is_time else "MODE: KILL LIMIT"
	_lobby_mode_btn.disabled = not is_h
	_lobby_kills_row.visible = not is_time
	_lobby_time_row.visible = is_time

	_lobby_kills_val.text = "KILLS: %d" % NetworkManager.lobby_kill_limit
	var k_presets := [5, 10, 15, 20]
	for i in range(_lobby_kills_presets.size()):
		var kb: Button = _lobby_kills_presets[i]
		_set_btn_active_if_changed(kb, NetworkManager.lobby_kill_limit == k_presets[i], 7)
		kb.disabled = not is_h

	var ds: int = NetworkManager.lobby_duration_sec
	_lobby_time_val.text = "TIME: %02d:%02d" % [floori(float(ds) / 60.0), ds % 60]
	var t_presets := [60, 120, 180, 300, 600]
	for i in range(_lobby_time_presets.size()):
		var tb: Button = _lobby_time_presets[i]
		_set_btn_active_if_changed(tb, ds == t_presets[i], 7)
		tb.disabled = not is_h

	for cb in _lobby_custom_controls:
		cb.disabled = not is_h

	for did in _lobby_drops_btns.keys():
		var db: Button = _lobby_drops_btns[did] as Button
		_set_btn_active_if_changed(db, NetworkManager.lobby_drop_freq == str(did), 7)
		db.disabled = not is_h

	_lobby_start_btn.visible = is_h
	_lobby_wait_label.visible = not is_h

	var roster_sig: String = str(NetworkManager.peer_info)
	if _lobby_players_box.has_meta("roster_sig") and str(_lobby_players_box.get_meta("roster_sig")) == roster_sig:
		return
	_lobby_players_box.set_meta("roster_sig", roster_sig)
	for ch in _lobby_players_box.get_children():
		ch.queue_free()
	var keys: Array = NetworkManager.peer_info.keys()
	keys.sort()
	for pid_k in keys:
		var info: Dictionary = NetworkManager.peer_info[pid_k]
		var hid: String = str(info.get("hero", "fox"))
		var h: Dictionary = GameState.HEROES.get(hid, GameState.HEROES["fox"])
		var col: Color = GameState.get_player_color(int(info.get("color_idx", 0)))
		var row_panel := _make_rect_panel(Color(0.32, 0.36, 0.56, 0.90), Color("#ffd982") if bool(info.get("is_host", false)) else Color("#3e2b42"), 2)
		row_panel.custom_minimum_size = Vector2(0, 26)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var icon := TextureRect.new()
		icon.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h["row"]), 24)
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = col
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(icon)
		var nm_lbl := UiTheme.make_label(str(info.get("name", "PLAYER")).to_upper(), 8, col)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(nm_lbl)
		var role_txt: String = "HOST" if bool(info.get("is_host", false)) else "READY"
		var r_lbl := UiTheme.make_label(role_txt, 7, Color("#ffd982") if bool(info.get("is_host", false)) else Color("#6dd1b8"))
		r_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(r_lbl)
		row_panel.add_child(hb)
		_lobby_players_box.add_child(row_panel)

# ---------------------------------------------------------------------------
# Player Username, Character & Colour Customization Modal (Only hero selector!)
# ---------------------------------------------------------------------------
func _build_customizer_panel() -> void:
	_custom_root = Control.new()
	_custom_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_custom_root.visible = false
	add_child(_custom_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.72)
	_custom_root.add_child(dim)

	_custom_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	_custom_box.set_anchors_preset(Control.PRESET_CENTER)
	_custom_box.position = Vector2(-228, -155)
	_custom_box.size = Vector2(456, 310)
	_custom_root.add_child(_custom_box)

	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 14)
	vb.size = Vector2(420, 282)
	vb.add_theme_constant_override("separation", 8)
	_custom_box.add_child(vb)

	var hdr := UiTheme.make_label("CHARACTER & NAME", 11, Color("#ffd982"))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hdr)

	# Live Preview Box (tinted character + username right beside avatar!)
	var prev_panel := _make_rect_panel(Color("#54628d"), Color("#3e2b42"), 2)
	prev_panel.custom_minimum_size = Vector2(0, 62)
	var phb := HBoxContainer.new()
	phb.alignment = BoxContainer.ALIGNMENT_CENTER
	phb.add_theme_constant_override("separation", 14)
	_custom_preview_sprite = TextureRect.new()
	_custom_preview_sprite.custom_minimum_size = Vector2(48, 48)
	_custom_preview_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_custom_preview_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_custom_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	phb.add_child(_custom_preview_sprite)
	_custom_preview_name = UiTheme.make_label("RANGER", 12, Color.WHITE)
	_custom_preview_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	phb.add_child(_custom_preview_name)
	prev_panel.add_child(phb)
	vb.add_child(prev_panel)

	# Username input
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	var nl := UiTheme.make_label("NAME:", 9, Color("#fff7ec"))
	nl.custom_minimum_size = Vector2(64, 34)
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(nl)
	_custom_name_edit = LineEdit.new()
	_custom_name_edit.max_length = 14
	_custom_name_edit.placeholder_text = "ENTER USERNAME"
	_custom_name_edit.custom_minimum_size = Vector2(0, 34)
	_custom_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f: FontFile = UiTheme.get_font()
	if f != null:
		_custom_name_edit.add_theme_font_override("font", f)
	_custom_name_edit.add_theme_font_size_override("font_size", 9)
	_custom_name_edit.text_changed.connect(func(new_t: String):
		var clean: String = GameState.get_sanitized_name(new_t)
		_custom_preview_name.text = clean.to_upper() if clean != "" else "ENTER NAME"
		_custom_err_label.text = ""
	)
	name_row.add_child(_custom_name_edit)
	vb.add_child(name_row)

	# All 4 Characters (dedicated hero selection!)
	var h_row := HBoxContainer.new()
	h_row.alignment = BoxContainer.ALIGNMENT_CENTER
	h_row.add_theme_constant_override("separation", 8)
	for hid: String in ["fox", "bear", "mouse", "bunny"]:
		var h: Dictionary = GameState.HEROES[hid]
		var hb := Button.new()
		hb.custom_minimum_size = Vector2(82, 46)
		hb.icon = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h["row"]), 24)
		hb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hb.expand_icon = true
		var cap_h: String = hid
		hb.pressed.connect(func():
			_draft_hero = cap_h
			_refresh_customizer_preview()
			AudioManager.play_sfx("select-a", -5.0)
		)
		h_row.add_child(hb)
		_custom_hero_btns[hid] = hb
	vb.add_child(h_row)

	# 8 Colour Swatches (works on ALL 4 characters!)
	var c_row := HBoxContainer.new()
	c_row.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row.add_theme_constant_override("separation", 6)
	for ci in range(GameState.PLAYER_COLORS.size()):
		var cd: Dictionary = GameState.PLAYER_COLORS[ci]
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(40, 26)
		var sw := StyleBoxFlat.new()
		sw.bg_color = cd["color"] as Color
		sw.border_color = Color("#fff7ec")
		sw.border_width_left = 1
		sw.border_width_top = 1
		sw.border_width_right = 1
		sw.border_width_bottom = 1
		cb.add_theme_stylebox_override("normal", sw)
		cb.add_theme_stylebox_override("hover", sw)
		cb.add_theme_stylebox_override("pressed", sw)
		var cap_c: int = ci
		cb.pressed.connect(func():
			_draft_color_idx = cap_c
			_refresh_customizer_preview()
			AudioManager.play_sfx("select-a", -6.0)
		)
		c_row.add_child(cb)
		_custom_color_btns.append(cb)
	vb.add_child(c_row)

	_custom_err_label = UiTheme.make_label("", 8, Color("#ff8a7a"))
	_custom_err_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_custom_err_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	var cancel_b := Button.new()
	cancel_b.text = "CANCEL"
	cancel_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(cancel_b, false, 9)
	cancel_b.pressed.connect(func(): _custom_root.visible = false)
	btn_row.add_child(cancel_b)
	var ok_b := Button.new()
	ok_b.text = "CONFIRM"
	ok_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(ok_b, true, 9)
	ok_b.pressed.connect(_confirm_customizer)
	btn_row.add_child(ok_b)
	vb.add_child(btn_row)

func _refresh_customizer_preview() -> void:
	var h: Dictionary = GameState.HEROES.get(_draft_hero, GameState.HEROES["fox"])
	var col: Color = GameState.get_player_color(_draft_color_idx)
	_custom_preview_sprite.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h["row"]), 24)
	_custom_preview_sprite.modulate = col
	var clean_nm: String = GameState.get_sanitized_name(_custom_name_edit.text)
	_custom_preview_name.text = clean_nm.to_upper() if clean_nm != "" else "ENTER NAME"
	_custom_preview_name.add_theme_color_override("font_color", col)
	for hid_k in _custom_hero_btns.keys():
		var b: Button = _custom_hero_btns[hid_k] as Button
		UiTheme.style_button(b, str(hid_k) == _draft_hero, 8)
		b.modulate = col if str(hid_k) == _draft_hero else Color.WHITE
	for ci in range(_custom_color_btns.size()):
		var sb := StyleBoxFlat.new()
		sb.bg_color = GameState.get_player_color(ci)
		var sel: bool = (ci == _draft_color_idx)
		sb.border_color = Color("#ffd982") if sel else Color("#382b3e")
		var bw: int = 3 if sel else 1
		sb.border_width_left = bw
		sb.border_width_top = bw
		sb.border_width_right = bw
		sb.border_width_bottom = bw
		var btn: Button = _custom_color_btns[ci]
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)

func _confirm_customizer() -> void:
	var clean_nm: String = GameState.get_sanitized_name(_custom_name_edit.text)
	if clean_nm == "":
		_custom_err_label.text = "! USERNAME CANNOT BE EMPTY"
		AudioManager.play_sfx("error-a", -5.0)
		return
	GameState.player_name = clean_nm
	GameState.selected_hero = _draft_hero
	GameState.player_color_idx = _draft_color_idx
	GameState.save_data()
	_custom_root.visible = false
	emit_signal("profile_updated")
	AudioManager.play_sfx("coin-d", -4.0)
	refresh()
	if _custom_after_action == "mp":
		_open_mp_menu()
	elif _custom_after_action == "host":
		if NetworkManager.host_game():
			GameState.phase = "LOBBY"
			open_lobby()
	_custom_after_action = ""

func _build_rebind_banner() -> void:
	_rebind_banner = Control.new()
	_rebind_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rebind_banner.visible = false
	add_child(_rebind_banner)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.06, 0.12, 0.72)
	_rebind_banner.add_child(dim)

	var box := UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_CRIMSON.x, AssetCatalog.UI_PANEL_CRIMSON.y)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-150, -36)
	box.size = Vector2(300, 72)
	_rebind_banner.add_child(box)
	_rebind_box = box

	_rebind_banner_label = UiTheme.make_label("PRESS KEY (ESC CANCEL)", 9, Color("#fff7ec"))
	_rebind_banner_label.position = Vector2(12, 16)
	_rebind_banner_label.size = Vector2(276, 40)
	_rebind_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rebind_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rebind_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_rebind_banner_label)

func _begin_rebind(action: String) -> void:
	_waiting_rebind_action = action
	var friendly: String = str(SettingsManager.ACTION_LABELS.get(action, action)).to_upper()
	_rebind_banner_label.text = "PRESS KEY FOR %s\n(ESC TO CANCEL)" % friendly
	_rebind_banner.visible = true

func _build_dialogue() -> void:
	_dialogue_root = Control.new()
	_dialogue_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_root.visible = false
	add_child(_dialogue_root)

	var box := UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_CRIMSON.x, AssetCatalog.UI_PANEL_CRIMSON.y)
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-228, -112)
	box.size = Vector2(456, 98)
	_dialogue_root.add_child(box)
	_dialogue_box = box

	_dlg_portrait = TextureRect.new()
	_dlg_portrait.position = Vector2(12, 18)
	_dlg_portrait.size = Vector2(44, 44)
	_dlg_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(_dlg_portrait)

	_dlg_speaker = UiTheme.make_label("", 8, Color("#ffd982"))
	_dlg_speaker.position = Vector2(64, 8)
	box.add_child(_dlg_speaker)

	_dlg_text = UiTheme.make_label("", 8, Color("#fff7ec"))
	_dlg_text.position = Vector2(64, 22)
	_dlg_text.size = Vector2(376, 36)
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_dlg_text)

	_dlg_buttons = HBoxContainer.new()
	_dlg_buttons.position = Vector2(64, 60)
	_dlg_buttons.size = Vector2(378, 28)
	_dlg_buttons.alignment = BoxContainer.ALIGNMENT_END
	_dlg_buttons.add_theme_constant_override("separation", 6)
	box.add_child(_dlg_buttons)

func _build_end() -> void:
	_end_root = Control.new()
	_end_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_root.visible = false
	add_child(_end_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.56)
	_end_root.add_child(dim)

	_end_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_CRIMSON.x, AssetCatalog.UI_PANEL_CRIMSON.y)
	_end_box.set_anchors_preset(Control.PRESET_CENTER)
	_end_box.position = Vector2(-158, -124)
	_end_box.size = Vector2(316, 248)
	_end_root.add_child(_end_box)

	var vb := VBoxContainer.new()
	vb.position = Vector2(22, 16)
	vb.size = Vector2(272, 216)
	vb.add_theme_constant_override("separation", 7)
	_end_box.add_child(vb)

	var skull := TextureRect.new()
	skull.texture = AssetCatalog.get_ui_icon(AssetCatalog.UI_SKULL_BIG)
	skull.custom_minimum_size = Vector2(26, 26)
	skull.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vb.add_child(skull)

	_end_title = UiTheme.make_label("", 12, Color("#fff7ec"))
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_end_title)

	_end_cause = UiTheme.make_label("", 8, Color("#ffd982"))
	_end_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_end_cause)

	_end_stats = UiTheme.make_label("", 8, Color("#fff7ec"))
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_end_stats)

	_respawn_btn = Button.new()
	_respawn_btn.text = "RESPAWN"
	_respawn_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(_respawn_btn, true, 9)
	_respawn_btn.pressed.connect(func(): emit_signal("respawn_requested"))
	vb.add_child(_respawn_btn)
	_end_default_btn = _respawn_btn
	_bind_arrow(_respawn_btn)

	var again := Button.new()
	again.text = "PLAY AGAIN"
	again.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(again, false, 9)
	again.pressed.connect(func(): emit_signal("restart_requested"))
	vb.add_child(again)
	_end_again_btn = again
	_bind_arrow(again)

	var title := Button.new()
	title.text = "MAIN MENU"
	title.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(title, false, 9)
	title.pressed.connect(func(): emit_signal("title_requested"))
	vb.add_child(title)
	_bind_arrow(title)

func _build_pvp_end() -> void:
	_pvp_end_root = Control.new()
	_pvp_end_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pvp_end_root.visible = false
	add_child(_pvp_end_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.10, 0.08, 0.14, 0.74)
	_pvp_end_root.add_child(dim)

	_pvp_end_box = UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_CRIMSON.x, AssetCatalog.UI_PANEL_CRIMSON.y)
	_pvp_end_box.set_anchors_preset(Control.PRESET_CENTER)
	_pvp_end_box.position = Vector2(-218, -154)
	_pvp_end_box.size = Vector2(436, 308)
	_pvp_end_root.add_child(_pvp_end_box)

	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 14)
	vb.size = Vector2(400, 280)
	vb.add_theme_constant_override("separation", 7)
	_pvp_end_box.add_child(vb)

	# Winner highlight header (avatar + username + match reason!)
	var win_card := _make_rect_panel(Color("#4c354b"), Color("#ffd982"), 2)
	win_card.custom_minimum_size = Vector2(0, 48)
	var whb := HBoxContainer.new()
	whb.alignment = BoxContainer.ALIGNMENT_CENTER
	whb.add_theme_constant_override("separation", 10)
	_pvp_end_winner_avatar = TextureRect.new()
	_pvp_end_winner_avatar.custom_minimum_size = Vector2(36, 36)
	_pvp_end_winner_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pvp_end_winner_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pvp_end_winner_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	whb.add_child(_pvp_end_winner_avatar)
	var w_txt_vb := VBoxContainer.new()
	w_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	w_txt_vb.add_theme_constant_override("separation", 2)
	_pvp_end_title = UiTheme.make_label("MATCH OVER", 11, Color("#ffd982"))
	w_txt_vb.add_child(_pvp_end_title)
	_pvp_end_reason = UiTheme.make_label("", 8, Color("#fff7ec"))
	w_txt_vb.add_child(_pvp_end_reason)
	whb.add_child(w_txt_vb)
	win_card.add_child(whb)
	vb.add_child(win_card)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 160)
	vb.add_child(sc)
	_pvp_end_list = VBoxContainer.new()
	_pvp_end_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_end_list.add_theme_constant_override("separation", 4)
	sc.add_child(_pvp_end_list)

	_pvp_end_wait_lbl = UiTheme.make_label("WAITING FOR HOST...", 7, Color("#c3c6e9"))
	_pvp_end_wait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_pvp_end_wait_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	_pvp_rematch_btn = Button.new()
	_pvp_rematch_btn.text = "REMATCH"
	_pvp_rematch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_rematch_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(_pvp_rematch_btn, true, 9)
	_pvp_rematch_btn.pressed.connect(func(): emit_signal("restart_requested"))
	btn_row.add_child(_pvp_rematch_btn)

	_pvp_lobby_btn = Button.new()
	_pvp_lobby_btn.text = "LOBBY"
	_pvp_lobby_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_lobby_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(_pvp_lobby_btn, false, 9)
	_pvp_lobby_btn.pressed.connect(func(): emit_signal("lobby_requested"))
	btn_row.add_child(_pvp_lobby_btn)

	var menu_b := Button.new()
	menu_b.text = "MAIN MENU"
	menu_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_b.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(menu_b, false, 9)
	menu_b.pressed.connect(func(): emit_signal("title_requested"))
	btn_row.add_child(menu_b)
	vb.add_child(btn_row)

func _build_touch_controls() -> void:
	_touch_root = Control.new()
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.visible = false
	add_child(_touch_root)

	# Customizable visible/invisible Move & Aim Joysticks (default opacity 0%, crank up to 100% in Layout Editor!)
	_move_joy_view = Control.new()
	_move_joy_view.size = Vector2(78, 78)
	_move_joy_view.pivot_offset = Vector2(39, 39)
	_move_joy_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_move_joy_view.draw.connect(func(): _draw_joystick(_move_joy_view, _move_joy_vec, Color("#6dd1b8")))
	_touch_root.add_child(_move_joy_view)

	_aim_joy_view = Control.new()
	_aim_joy_view.size = Vector2(78, 78)
	_aim_joy_view.pivot_offset = Vector2(39, 39)
	_aim_joy_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_joy_view.draw.connect(func(): _draw_joystick(_aim_joy_view, _aim_joy_vec, Color("#ffd982")))
	_touch_root.add_child(_aim_joy_view)

	# Dedicated square Fire button styled identically to the USE button asset (touch-only, customizable!)
	var fire_np: NinePatchRect = UiTheme.make_nine_patch(AssetCatalog.UI_BTN_CRIMSON.x, AssetCatalog.UI_BTN_CRIMSON.y)
	fire_np.patch_margin_left = 6
	fire_np.patch_margin_right = 6
	fire_np.patch_margin_top = 6
	fire_np.patch_margin_bottom = 6
	fire_np.size = Vector2(54, 54)
	fire_np.pivot_offset = Vector2(27, 27)
	fire_np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire_np.draw.connect(_draw_fire_button)
	_fire_btn_view = fire_np
	_touch_root.add_child(_fire_btn_view)

	_touch_btns_row = HBoxContainer.new()
	_touch_btns_row.size = Vector2(200, 30)
	_touch_btns_row.pivot_offset = Vector2(100, 15)
	_touch_btns_row.add_theme_constant_override("separation", 4)
	_touch_root.add_child(_touch_btns_row)

	for pair in [["DASH", "dash_pressed"], ["RLD", "reload_pressed"], ["DROP", "drop_pressed"], ["USE", "interact_pressed"]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 28)
		b.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(b, str(pair[0]) == "USE", 7)
		var sig: String = str(pair[1])
		if _is_android_ui():
			b.button_down.connect(func(): emit_signal(sig))
		else:
			b.pressed.connect(func(): emit_signal(sig))
		_touch_btns_row.add_child(b)

func _draw_joystick(ctrl: Control, vec: Vector2, accent: Color) -> void:
	var c: Vector2 = ctrl.size * 0.5
	var base_r: float = minf(c.x, c.y) - 4.0
	var knob_r: float = base_r * 0.42
	var is_aim: bool = (ctrl == _aim_joy_view)
	var active: bool = (ctrl == _move_joy_view and _move_touch_id != -1) or (is_aim and _aim_touch_id != -1)
	var dual_zone: bool = is_aim and SettingsManager.is_mobile_right_dual_zone()
	var firing_zone: bool = dual_zone and _aim_zone_firing
	var knob_travel: float = base_r - knob_r * 0.72
	var knob_pos: Vector2 = c + vec.limit_length(1.0) * knob_travel
	var draw_accent: Color = Color("#ff8a65") if firing_zone else accent
	ctrl.draw_circle(c, base_r, Color(0.22, 0.17, 0.24, 0.58 if active else 0.44))
	ctrl.draw_arc(c, base_r, 0.0, TAU, 32, Color("#ff8a65") if firing_zone else (Color("#fff7ec") if active else draw_accent), 2.5 if active else 2.0)
	if dual_zone:
		var thr_r: float = clampf(SettingsManager.mobile_fire_threshold, 0.45, 0.92) * knob_travel
		var thr_col: Color = Color(1.0, 0.54, 0.40, 0.72 if firing_zone else 0.48)
		ctrl.draw_arc(c, thr_r, 0.0, TAU, 32, thr_col, 1.8 if firing_zone else 1.2)
	ctrl.draw_line(c + Vector2(-base_r * 0.35, 0), c + Vector2(base_r * 0.35, 0), Color(1, 1, 1, 0.36 if active else 0.28), 1.0)
	ctrl.draw_line(c + Vector2(0, -base_r * 0.35), c + Vector2(0, base_r * 0.35), Color(1, 1, 1, 0.36 if active else 0.28), 1.0)
	ctrl.draw_circle(knob_pos, knob_r, Color("#47324b"))
	ctrl.draw_circle(knob_pos, knob_r - 2.0, Color("#ff8a65") if firing_zone else (Color("#fff7ec") if active else draw_accent))

func _draw_fire_button() -> void:
	if _fire_btn_view == null:
		return
	var active: bool = (_fire_touch_id != -1)
	# Match USE button pressed tint exactly
	_fire_btn_view.self_modulate = Color(0.84, 0.80, 0.86, 1.0) if active else Color.WHITE
	var c: Vector2 = _fire_btn_view.size * 0.5
	var fnt: Font = UiTheme.get_font()
	var fsize: int = 18
	var txt: String = "F"
	var tsz: Vector2 = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var asc: float = fnt.get_ascent(fsize)
	var desc: float = fnt.get_descent(fsize)
	var pos := Vector2(c.x - tsz.x * 0.5, c.y + (asc - desc) * 0.5)
	_fire_btn_view.draw_string(fnt, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#ffeec2") if active else Color("#fff7ec"))

func _draw_weapon_reload_ring() -> void:
	if _reload_ring == null:
		return
	var melee_cooling: bool = (GameState.active_slot == 2 and GameState.is_melee_cooling)
	if not GameState.is_reloading and not melee_cooling:
		return
	var c: Vector2 = _reload_ring.size * 0.5
	var r: float = minf(c.x, c.y) - 6.0
	var prog: float = clampf(GameState.melee_cd_progress if melee_cooling else GameState.reload_progress, 0.0, 1.0)
	var arc_col: Color = Color("#ff9d6e") if melee_cooling else Color("#ffd982")
	# Soft dark circular backing so the progress arc pops cleanly over any weapon sprite
	_reload_ring.draw_circle(c, r + 2.5, Color(0.16, 0.12, 0.20, 0.62))
	_reload_ring.draw_arc(c, r, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.22), 3.0)
	if prog > 0.01:
		_reload_ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, arc_col, 3.2)

func _get_layout_base_size(id: String) -> Vector2:
	match id:
		"hud_stats": return Vector2(128, 98)
		"minimap": return Vector2(60, 60)
		"weapon_bar": return Vector2(206, 50)
		"move_joy": return Vector2(78, 78)
		"aim_joy": return Vector2(78, 78)
		"fire_btn": return Vector2(54, 54)
		"touch_btns": return Vector2(200, 30)
	return Vector2(80, 40)

func _get_layout_anchor_origin(anchor: String, vp: Vector2) -> Vector2:
	match anchor:
		"top_left": return Vector2.ZERO
		"top_right": return Vector2(vp.x, 0.0)
		"center_bottom": return Vector2(vp.x * 0.5, vp.y)
		"bottom_left": return Vector2(0.0, vp.y)
		"bottom_right": return Vector2(vp.x, vp.y)
	return Vector2.ZERO

func _apply_hud_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(640, 360)
	var safe: Rect2 = SettingsManager.get_safe_rect_px(vp)
	var mapping := {
		"hud_stats": _hud_stats_group,
		"minimap": _radar_bg,
		"weapon_bar": _slot_frame,
		"move_joy": _move_joy_view,
		"aim_joy": _aim_joy_view,
		"fire_btn": _fire_btn_view,
		"touch_btns": _touch_btns_row,
	}
	for id: String in mapping.keys():
		var ctrl: Control = mapping[id] as Control
		if ctrl == null:
			continue
		var item: Dictionary = SettingsManager.get_layout_item(id)
		var base_sz: Vector2 = _get_layout_base_size(id)
		var sb: Vector2 = SettingsManager.get_layout_scale_bounds(id)
		var sc: float = clampf(float(item.get("scale", 1.0)), sb.x, sb.y)
		var op: float = clampf(float(item.get("opacity", 1.0)), 0.0, 1.0)
		var origin: Vector2 = _get_layout_anchor_origin(str(item.get("anchor", "center_bottom")), vp)
		ctrl.anchor_left = 0.0
		ctrl.anchor_right = 0.0
		ctrl.anchor_top = 0.0
		ctrl.anchor_bottom = 0.0
		ctrl.size = base_sz
		ctrl.pivot_offset = base_sz * 0.5
		ctrl.scale = Vector2(sc, sc)
		var pos := origin + Vector2(float(item.get("ox", 0.0)), float(item.get("oy", 0.0)))
		var half_w: float = base_sz.x * 0.5
		var half_h: float = base_sz.y * 0.5
		var min_x: float = safe.position.x + half_w * (sc - 1.0)
		var max_x: float = maxf(min_x, safe.end.x - base_sz.x - half_w * (sc - 1.0))
		var min_y: float = safe.position.y + half_h * (sc - 1.0)
		var max_y: float = maxf(min_y, safe.end.y - base_sz.y - half_h * (sc - 1.0))
		pos.x = clampf(pos.x, min_x, max_x)
		pos.y = clampf(pos.y, min_y, max_y)
		ctrl.position = pos
		if id == "move_joy" or id == "aim_joy" or id == "fire_btn":
			ctrl.visible = _layout_editor_open or (op > 0.01)
			ctrl.modulate.a = op
			ctrl.queue_redraw()
		elif id == "touch_btns" or id == "hud_stats" or id == "minimap":
			ctrl.modulate.a = op
	# On Android, keep slot warning, interact button & pause button clear of customizable elements
	if _is_android_ui() and _slot_frame != null:
		var wb_rect: Rect2 = _get_layout_rect("weapon_bar")
		if _slot_warn_box != null:
			_slot_warn_box.anchor_left = 0.0
			_slot_warn_box.anchor_right = 0.0
			_slot_warn_box.anchor_top = 0.0
			_slot_warn_box.anchor_bottom = 0.0
			_slot_warn_box.position = Vector2(clampf(wb_rect.get_center().x - 68.0, safe.position.x + 4.0, safe.end.x - 140.0), maxf(safe.position.y + 32.0, wb_rect.position.y - 26.0))
		if _interact_btn != null:
			_interact_btn.anchor_left = 0.0
			_interact_btn.anchor_right = 0.0
			_interact_btn.anchor_top = 0.0
			_interact_btn.anchor_bottom = 0.0
			_interact_btn.position = Vector2(clampf(wb_rect.get_center().x - 92.0, safe.position.x + 4.0, safe.end.x - 188.0), maxf(safe.position.y + 36.0, wb_rect.position.y - 54.0))
		if _pause_btn != null and _radar_bg != null:
			var mm_rect: Rect2 = _get_layout_rect("minimap")
			var pb_x: float = mm_rect.position.x - 42.0
			if pb_x < safe.get_center().x + 48.0:
				pb_x = clampf(mm_rect.get_center().x - 18.0, safe.position.x + 4.0, safe.end.x - 40.0)
				_pause_btn.position = Vector2(pb_x, minf(safe.end.y - 40.0, mm_rect.end.y + 6.0))
			else:
				_pause_btn.position = Vector2(pb_x, safe.position.y + 4.0)
	if _layout_canvas != null:
		_layout_canvas.queue_redraw()

func _get_layout_rect(id: String) -> Rect2:
	var ctrl: Control = null
	match id:
		"hud_stats": ctrl = _hud_stats_group
		"minimap": ctrl = _radar_bg
		"weapon_bar": ctrl = _slot_frame
		"move_joy": ctrl = _move_joy_view
		"aim_joy": ctrl = _aim_joy_view
		"fire_btn": ctrl = _fire_btn_view
		"touch_btns": ctrl = _touch_btns_row
	if ctrl != null and is_instance_valid(ctrl):
		var c_pos: Vector2 = ctrl.position
		var c_sz: Vector2 = ctrl.size
		var sc_v: float = ctrl.scale.x
		var center: Vector2 = c_pos + c_sz * 0.5
		var eff_sz: Vector2 = c_sz * sc_v
		return Rect2(center - eff_sz * 0.5, eff_sz)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var item: Dictionary = SettingsManager.get_layout_item(id)
	var base_sz: Vector2 = _get_layout_base_size(id)
	var sb2: Vector2 = SettingsManager.get_layout_scale_bounds(id)
	var sc: float = clampf(float(item.get("scale", 1.0)), sb2.x, sb2.y)
	var origin: Vector2 = _get_layout_anchor_origin(str(item.get("anchor", "center_bottom")), vp)
	var pos: Vector2 = origin + Vector2(float(item.get("ox", 0.0)), float(item.get("oy", 0.0)))
	var center2: Vector2 = pos + base_sz * 0.5
	var eff_sz2: Vector2 = base_sz * sc
	return Rect2(center2 - eff_sz2 * 0.5, eff_sz2)

func _build_layout_editor() -> void:
	_layout_editor_root = Control.new()
	_layout_editor_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layout_editor_root.visible = false
	add_child(_layout_editor_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.06, 0.12, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_editor_root.add_child(dim)

	_layout_canvas = Control.new()
	_layout_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layout_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_canvas.draw.connect(_draw_layout_guides)
	_layout_editor_root.add_child(_layout_canvas)

	var bar := UiTheme.make_nine_patch(AssetCatalog.UI_PANEL_SLATE.x, AssetCatalog.UI_PANEL_SLATE.y)
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -254.0
	bar.offset_right = 254.0
	bar.offset_top = 6.0
	bar.offset_bottom = 154.0 if _is_android_ui() else 124.0
	_layout_editor_root.add_child(bar)
	_layout_bar = bar

	var vb := VBoxContainer.new()
	vb.position = Vector2(12, 8)
	vb.size = Vector2(484, 136 if _is_android_ui() else 106)
	vb.add_theme_constant_override("separation", 5)
	bar.add_child(vb)

	# 2 neat rows of tabs so all 7 customizable elements are wide & easy to tap on phones
	var tabs_row1 := HBoxContainer.new()
	tabs_row1.add_theme_constant_override("separation", 5)
	for entry in [["hud_stats", "TOP HUD"], ["minimap", "MAP"], ["weapon_bar", "WEAPON BAR"], ["touch_btns", "BUTTONS"]]:
		var eid: String = str(entry[0])
		var tb := Button.new()
		tb.text = str(entry[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 30 if _is_android_ui() else 26)
		tb.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(tb, eid == _layout_selected, 7)
		tb.pressed.connect(func():
			_select_layout_element(eid)
			AudioManager.play_sfx("select-a", -5.0)
		)
		tabs_row1.add_child(tb)
		_layout_tab_btns[eid] = tb
	vb.add_child(tabs_row1)

	var tabs_row2 := HBoxContainer.new()
	tabs_row2.add_theme_constant_override("separation", 5)
	for entry in [["move_joy", "MOVE JOY"], ["aim_joy", "AIM JOY"], ["fire_btn", "FIRE BTN"]]:
		var eid2: String = str(entry[0])
		var tb2 := Button.new()
		tb2.text = str(entry[1])
		tb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb2.custom_minimum_size = Vector2(0, 30 if _is_android_ui() else 26)
		tb2.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(tb2, eid2 == _layout_selected, 7)
		tb2.pressed.connect(func():
			_select_layout_element(eid2)
			AudioManager.play_sfx("select-a", -5.0)
		)
		tabs_row2.add_child(tb2)
		_layout_tab_btns[eid2] = tb2
	vb.add_child(tabs_row2)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)

	var sl_txt: Label = UiTheme.make_label("SIZE", 7, Color("#fff7ec"))
	sl_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(sl_txt)
	_layout_size_slider = _new_slider()
	_layout_size_slider.min_value = 0.65
	_layout_size_slider.max_value = 1.65
	_layout_size_slider.step = 0.05
	_layout_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_touch_slider_friendly(_layout_size_slider)
	_layout_size_slider.value_changed.connect(func(v: float):
		var it: Dictionary = SettingsManager.get_layout_item(_layout_selected)
		_layout_size_label.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.set_layout_item(_layout_selected, float(it["ox"]), float(it["oy"]), v, float(it["opacity"]))
	)
	controls.add_child(_layout_size_slider)
	_layout_size_label = UiTheme.make_label("100%", 7, Color("#ffd982"))
	_layout_size_label.custom_minimum_size = Vector2(36, 20)
	_layout_size_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(_layout_size_label)

	var op_txt: Label = UiTheme.make_label("OPAC", 7, Color("#fff7ec"))
	op_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(op_txt)
	_layout_opac_slider = _new_slider()
	_layout_opac_slider.min_value = 0.0
	_layout_opac_slider.max_value = 1.0
	_layout_opac_slider.step = 0.05
	_layout_opac_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_touch_slider_friendly(_layout_opac_slider)
	_layout_opac_slider.value_changed.connect(func(v: float):
		var it: Dictionary = SettingsManager.get_layout_item(_layout_selected)
		_layout_opac_label.text = "%d%%" % int(round(v * 100.0))
		SettingsManager.set_layout_item(_layout_selected, float(it["ox"]), float(it["oy"]), float(it["scale"]), v)
	)
	controls.add_child(_layout_opac_slider)
	_layout_opac_label = UiTheme.make_label("100%", 7, Color("#ffd982"))
	_layout_opac_label.custom_minimum_size = Vector2(36, 20)
	_layout_opac_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(_layout_opac_label)

	var rst_b := Button.new()
	rst_b.text = "RESET"
	rst_b.custom_minimum_size = Vector2(58, 30 if _is_android_ui() else 28)
	rst_b.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(rst_b, false, 7)
	_connect_confirmed(rst_b, func():
		SettingsManager.reset_layout_to_default()
		_select_layout_element(_layout_selected)
		AudioManager.play_sfx("select-a", -4.0)
	)
	controls.add_child(rst_b)

	var done_b := Button.new()
	done_b.text = "DONE"
	done_b.custom_minimum_size = Vector2(58, 30 if _is_android_ui() else 28)
	done_b.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(done_b, true, 7)
	done_b.pressed.connect(func():
		SettingsManager.save_settings()
		close_layout_editor()
		AudioManager.play_sfx("select-a", -4.0)
	)
	controls.add_child(done_b)
	vb.add_child(controls)

	# Dedicated live Camera Zoom slider inside Layout Editor on Android ONLY!
	_layout_zoom_row = HBoxContainer.new()
	_layout_zoom_row.add_theme_constant_override("separation", 8)
	_layout_zoom_row.visible = _is_android_ui()
	var z_txt: Label = UiTheme.make_label("CAM ZOOM", 7, Color("#6dd1b8"))
	z_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_layout_zoom_row.add_child(z_txt)
	_layout_zoom_slider = _new_slider()
	_layout_zoom_slider.min_value = 1.0
	_layout_zoom_slider.max_value = 2.4
	_layout_zoom_slider.step = 0.05
	_layout_zoom_slider.value = SettingsManager.android_camera_zoom
	_layout_zoom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_touch_slider_friendly(_layout_zoom_slider)
	_layout_zoom_slider.value_changed.connect(func(v: float):
		_layout_zoom_label.text = "%.2fX" % v
		SettingsManager.set_android_camera_zoom(v)
	)
	_layout_zoom_row.add_child(_layout_zoom_slider)
	_layout_zoom_label = UiTheme.make_label("%.2fX" % SettingsManager.android_camera_zoom, 7, Color("#ffd982"))
	_layout_zoom_label.custom_minimum_size = Vector2(46, 20)
	_layout_zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_layout_zoom_row.add_child(_layout_zoom_label)
	vb.add_child(_layout_zoom_row)

func open_layout_editor() -> void:
	_reset_touch_sticks()
	_layout_editor_open = true
	_layout_editor_root.visible = true
	_hud_root.visible = true
	_touch_root.visible = true
	if _pause_root != null:
		_pause_root.visible = false
	_select_layout_element(_layout_selected)
	_apply_android_responsive_ui()
	_apply_hud_layout()

func close_layout_editor() -> void:
	if not _layout_editor_open:
		return
	_layout_editor_open = false
	_layout_dragging = false
	_layout_touch_id = -1
	if _layout_editor_root != null:
		_layout_editor_root.visible = false
	_apply_hud_layout()
	refresh()

func is_fire_button_held() -> bool:
	return _fire_touch_id != -1

func _joy_max_radius(joy_id: String) -> float:
	var r: Rect2 = _get_layout_rect(joy_id)
	return maxf(28.0, minf(r.size.x, r.size.y) * 0.5 - 4.0)

func _is_any_fire_active() -> bool:
	if _fire_touch_id != -1:
		return true
	if _aim_touch_id != -1:
		return _aim_zone_firing if SettingsManager.is_mobile_right_dual_zone() else true
	return false

func _reset_touch_sticks() -> void:
	if _move_touch_id != -1:
		_move_touch_id = -1
		_move_joy_vec = Vector2.ZERO
		if _move_joy_view != null: _move_joy_view.queue_redraw()
		emit_signal("touch_move_changed", Vector2.ZERO)
	if _aim_touch_id != -1 or _fire_touch_id != -1 or _aim_zone_firing:
		_aim_touch_id = -1
		_fire_touch_id = -1
		_aim_zone_firing = false
		_aim_joy_vec = Vector2.ZERO
		if _aim_joy_view != null: _aim_joy_view.queue_redraw()
		if _fire_btn_view != null: _fire_btn_view.queue_redraw()
		emit_signal("touch_aim_changed", Vector2.ZERO, false)

func _is_touch_over_interactive_hud(pos: Vector2) -> bool:
	if _pause_btn != null and _pause_btn.is_visible_in_tree() and _pause_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if _interact_btn != null and _interact_btn.is_visible_in_tree() and _interact_btn.get_global_rect().grow(6.0).has_point(pos):
		return true
	if _touch_btns_row != null and _touch_btns_row.is_visible_in_tree() and _get_layout_rect("touch_btns").grow(6.0).has_point(pos):
		return true
	if _slot_frame != null and _slot_frame.is_visible_in_tree() and _get_layout_rect("weapon_bar").grow(6.0).has_point(pos):
		return true
	return false

func _select_layout_element(eid: String) -> void:
	_layout_selected = eid
	for k in _layout_tab_btns.keys():
		UiTheme.style_button(_layout_tab_btns[k] as Button, str(k) == eid, 7)
	var it: Dictionary = SettingsManager.get_layout_item(eid)
	if _layout_size_slider != null:
		var sb: Vector2 = SettingsManager.get_layout_scale_bounds(eid)
		_layout_size_slider.min_value = sb.x
		_layout_size_slider.max_value = sb.y
		_layout_size_slider.set_value_no_signal(clampf(float(it.get("scale", 1.0)), sb.x, sb.y))
		_layout_size_label.text = "%d%%" % int(round(clampf(float(it.get("scale", 1.0)), sb.x, sb.y) * 100.0))
	if _layout_opac_slider != null:
		_layout_opac_slider.set_value_no_signal(float(it.get("opacity", 1.0)))
		_layout_opac_label.text = "%d%%" % int(round(float(it.get("opacity", 1.0)) * 100.0))
	if _layout_canvas != null:
		_layout_canvas.queue_redraw()

func _draw_layout_guides() -> void:
	if _layout_canvas == null or not _layout_editor_open:
		return
	var labels := {"hud_stats": "HUD", "minimap": "MAP", "weapon_bar": "BAR", "move_joy": "MOVE", "aim_joy": "AIM", "fire_btn": "FIRE", "touch_btns": "BTNS"}
	var f: FontFile = UiTheme.get_font()
	for eid: String in SettingsManager.LAYOUT_ELEMENTS:
		var r: Rect2 = _get_layout_rect(eid)
		var sel: bool = (eid == _layout_selected)
		var col: Color = Color("#ffd982") if sel else Color(0.76, 0.78, 0.91, 0.75)
		_layout_canvas.draw_rect(r.grow(3.0), Color(col.r, col.g, col.b, 0.14 if sel else 0.06), true)
		_layout_canvas.draw_rect(r.grow(3.0), col, false, 2.0 if sel else 1.0)
		if f != null:
			var it: Dictionary = SettingsManager.get_layout_item(eid)
			var txt: String = "%s %d%%" % [str(labels.get(eid, eid)), int(round(float(it.get("opacity", 1.0)) * 100.0))]
			var ty: float = r.position.y - 5.0 if r.position.y > 16.0 else r.end.y + 12.0
			_layout_canvas.draw_string(f, Vector2(r.position.x, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, col)

func _build_reticle() -> void:
	_crosshair = TextureRect.new()
	_crosshair.texture = AssetCatalog.get_aim_icon_tex("pistol", false)
	_crosshair.size = Vector2(24, 24)
	_crosshair.pivot_offset = Vector2(12, 12)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_crosshair)

	_hit_marker = TextureRect.new()
	_hit_marker.texture = AssetCatalog.make_icon_tex(AssetCatalog.WEAPONS_TEX, 9, 3, 24)
	_hit_marker.size = Vector2(20, 20)
	_hit_marker.pivot_offset = Vector2(10, 10)
	_hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hit_marker.visible = false
	add_child(_hit_marker)

	_reticle_reload_bg = ColorRect.new()
	_reticle_reload_bg.color = Color("#382b3e")
	_reticle_reload_bg.size = Vector2(24, 4)
	_reticle_reload_bg.visible = false
	_reticle_reload_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_reload_fill = ColorRect.new()
	_reticle_reload_fill.color = Color("#ffd982")
	_reticle_reload_fill.position = Vector2(1, 1)
	_reticle_reload_fill.size = Vector2(0, 2)
	_reticle_reload_bg.add_child(_reticle_reload_fill)
	add_child(_reticle_reload_bg)

func _build_menu_arrows() -> void:
	var arrow_tex: AtlasTexture = AssetCatalog.get_ui_icon(AssetCatalog.UI_CURSOR_ARROW)
	_menu_arrow_left = TextureRect.new()
	_menu_arrow_left.texture = arrow_tex
	_menu_arrow_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_arrow_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_arrow_left.size = Vector2(12, 12)
	_menu_arrow_left.pivot_offset = Vector2(6, 6)
	_menu_arrow_left.rotation = PI * 0.5 # Points RIGHT toward button
	_menu_arrow_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_arrow_left.z_index = 50
	_menu_arrow_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_menu_arrow_left.visible = false
	add_child(_menu_arrow_left)

	_menu_arrow_right = TextureRect.new()
	_menu_arrow_right.texture = arrow_tex
	_menu_arrow_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_arrow_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_arrow_right.size = Vector2(12, 12)
	_menu_arrow_right.pivot_offset = Vector2(6, 6)
	_menu_arrow_right.rotation = -PI * 0.5 # Points LEFT toward button
	_menu_arrow_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_arrow_right.z_index = 50
	_menu_arrow_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_menu_arrow_right.visible = false
	add_child(_menu_arrow_right)

func _input(event: InputEvent) -> void:
	if _waiting_rebind_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			var ke: InputEventKey = event as InputEventKey
			var kc: int = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			if kc == KEY_ESCAPE:
				_waiting_rebind_action = ""
				_rebind_banner.visible = false
				get_viewport().set_input_as_handled()
				return
			SettingsManager.rebind_action(_waiting_rebind_action, ke)
			_waiting_rebind_action = ""
			_rebind_banner.visible = false
			AudioManager.play_sfx("select-a", -3.0)
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.pressed:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if _waiting_rebind_action == "shoot" or mb.button_index != MOUSE_BUTTON_LEFT:
				SettingsManager.rebind_action(_waiting_rebind_action, mb)
				_waiting_rebind_action = ""
				_rebind_banner.visible = false
				AudioManager.play_sfx("select-a", -3.0)
				get_viewport().set_input_as_handled()
				return
		return

	if _layout_editor_open:
		var ev_pos: Vector2 = Vector2.ZERO
		var is_down: bool = false
		var is_up: bool = false
		var is_drag: bool = false
		if event is InputEventScreenTouch:
			ev_pos = event.position
			if event.pressed and _layout_touch_id == -1:
				is_down = true
				_layout_touch_id = event.index
			elif not event.pressed and event.index == _layout_touch_id:
				is_up = true
				_layout_touch_id = -1
		elif event is InputEventScreenDrag and _layout_dragging and event.index == _layout_touch_id:
			ev_pos = event.position
			is_drag = true
		elif not _is_android_ui() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			ev_pos = event.position
			is_down = event.pressed
			is_up = not event.pressed
		elif not _is_android_ui() and event is InputEventMouseMotion and _layout_dragging:
			ev_pos = event.position
			is_drag = true
		var bar_rect: Rect2 = _layout_bar.get_global_rect() if _layout_bar != null else Rect2(0, 0, 0, 100)
		if is_down:
			if bar_rect.has_point(ev_pos):
				_layout_dragging = false
				_layout_touch_id = -1
				return
			for eid: String in SettingsManager.LAYOUT_ELEMENTS:
				var r: Rect2 = _get_layout_rect(eid).grow(12.0)
				if r.has_point(ev_pos):
					_select_layout_element(eid)
					var it: Dictionary = SettingsManager.get_layout_item(eid)
					var vp_e: Vector2 = get_viewport().get_visible_rect().size
					var base_pos: Vector2 = _get_layout_anchor_origin(str(it["anchor"]), vp_e) + Vector2(float(it["ox"]), float(it["oy"]))
					_layout_drag_offset = ev_pos - base_pos
					_layout_dragging = true
					get_viewport().set_input_as_handled()
					return
			# Released without grabbing an element
			_layout_touch_id = -1
		elif is_up:
			_layout_dragging = false
			SettingsManager.save_settings()
		elif is_drag and _layout_dragging:
			var it_d: Dictionary = SettingsManager.get_layout_item(_layout_selected)
			var vp_d: Vector2 = get_viewport().get_visible_rect().size
			var origin_d: Vector2 = _get_layout_anchor_origin(str(it_d["anchor"]), vp_d)
			var new_pos: Vector2 = ev_pos - _layout_drag_offset
			SettingsManager.set_layout_item(_layout_selected, new_pos.x - origin_d.x, new_pos.y - origin_d.y, float(it_d["scale"]), float(it_d["opacity"]))
			get_viewport().set_input_as_handled()
		return

	if GameState.phase != "PLAYING" or not GameState.is_touch_ui() or _options_open:
		return
	var vw: float = get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			# Prevent joystick activation from stealing taps on DASH/RLD/DROP/USE, weapon slots, or Pause
			if _is_touch_over_interactive_hud(event.position):
				return
			# Dedicated round Fire button (highest priority on right side, multi-touch independent!)
			var near_fire: bool = _fire_btn_view != null and _fire_btn_view.visible and _get_layout_rect("fire_btn").grow(10.0).has_point(event.position)
			if near_fire and _fire_touch_id == -1:
				_fire_touch_id = event.index
				_fire_btn_view.queue_redraw()
				emit_signal("touch_aim_changed", _aim_joy_vec, true)
				get_viewport().set_input_as_handled()
				return
			var near_move: bool = _move_joy_view != null and _get_layout_rect("move_joy").grow(18.0).has_point(event.position)
			var near_aim: bool = _aim_joy_view != null and _get_layout_rect("aim_joy").grow(18.0).has_point(event.position)
			if (near_move or (not near_aim and event.position.x < vw * 0.5)) and _move_touch_id == -1:
				_move_touch_id = event.index
				_move_origin = _get_layout_rect("move_joy").get_center() if near_move else event.position
				_move_joy_vec = ((event.position - _move_origin) / _joy_max_radius("move_joy")).limit_length(1.0) if near_move else Vector2.ZERO
				if _move_joy_view != null: _move_joy_view.queue_redraw()
				emit_signal("touch_move_changed", _move_joy_vec)
				get_viewport().set_input_as_handled()
			elif (near_aim or event.position.x >= vw * 0.5) and _aim_touch_id == -1:
				_aim_touch_id = event.index
				_aim_origin = _get_layout_rect("aim_joy").get_center() if near_aim else event.position
				_aim_joy_vec = ((event.position - _aim_origin) / _joy_max_radius("aim_joy")).limit_length(1.0) if near_aim else Vector2.ZERO
				if SettingsManager.is_mobile_right_dual_zone():
					_aim_zone_firing = _aim_joy_vec.length() >= SettingsManager.mobile_fire_threshold
				else:
					_aim_zone_firing = true
				if _aim_joy_view != null: _aim_joy_view.queue_redraw()
				emit_signal("touch_aim_changed", _aim_joy_vec, _is_any_fire_active())
				get_viewport().set_input_as_handled()
		else:
			if event.index == _fire_touch_id:
				_fire_touch_id = -1
				if _fire_btn_view != null: _fire_btn_view.queue_redraw()
				emit_signal("touch_aim_changed", _aim_joy_vec, _is_any_fire_active())
				get_viewport().set_input_as_handled()
			elif event.index == _move_touch_id:
				_move_touch_id = -1
				_move_joy_vec = Vector2.ZERO
				if _move_joy_view != null: _move_joy_view.queue_redraw()
				emit_signal("touch_move_changed", Vector2.ZERO)
				get_viewport().set_input_as_handled()
			elif event.index == _aim_touch_id:
				_aim_touch_id = -1
				_aim_zone_firing = false
				_aim_joy_vec = Vector2.ZERO
				if _aim_joy_view != null: _aim_joy_view.queue_redraw()
				emit_signal("touch_aim_changed", Vector2.ZERO, _is_any_fire_active())
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _move_touch_id:
			_move_joy_vec = ((event.position - _move_origin) / _joy_max_radius("move_joy")).limit_length(1.0)
			if _move_joy_view != null: _move_joy_view.queue_redraw()
			emit_signal("touch_move_changed", _move_joy_vec)
			get_viewport().set_input_as_handled()
		elif event.index == _aim_touch_id:
			_aim_joy_vec = ((event.position - _aim_origin) / _joy_max_radius("aim_joy")).limit_length(1.0)
			if SettingsManager.is_mobile_right_dual_zone():
				var mag: float = _aim_joy_vec.length()
				var thr: float = SettingsManager.mobile_fire_threshold
				var exit_thr: float = maxf(0.25, thr - 0.06)
				if _aim_zone_firing:
					if mag < exit_thr:
						_aim_zone_firing = false
				elif mag >= thr:
					_aim_zone_firing = true
			else:
				_aim_zone_firing = true
			if _aim_joy_view != null: _aim_joy_view.queue_redraw()
			emit_signal("touch_aim_changed", _aim_joy_vec, _is_any_fire_active())
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_arrow_t += delta
	_reticle_time += delta
	_reticle_recoil = maxf(0.0, _reticle_recoil - delta * 6.0)
	_reticle_fire_flash = maxf(0.0, _reticle_fire_flash - delta)
	_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)

	if _kill_feed_timer > 0.0:
		_kill_feed_timer -= delta
		if _kill_feed_timer <= 0.0 and _kill_feed_label != null:
			_kill_feed_label.text = ""

	if _slot_warn_timer > 0.0:
		_slot_warn_timer -= delta
		if _slot_warn_box != null:
			_slot_warn_box.modulate.a = 0.72 + sin(_reticle_time * 14.0) * 0.28
		if _slot_warn_timer <= 0.0:
			_on_slot_warning_cleared()
			refresh()

	if _damage_vignette != null and _damage_vignette.color.a > 0.0:
		_damage_vignette.color.a = maxf(0.0, _damage_vignette.color.a - delta * 1.4)

	# Keep dash energy bar live every frame as stamina drains and regenerates
	if _stamina_fill != null and _hud_root != null and _hud_root.visible:
		var st_pct: float = clampf(GameState.stamina / maxf(1.0, GameState.max_stamina), 0.0, 1.0)
		_stamina_fill.size.x = 90.0 * st_pct
		_stamina_fill.color = Color("#7ef2d4") if st_pct >= 0.999 else Color("#56b29d")

	# Subtle warning pulse on match timer when <= 10s in PvP
	if _pvp_timer_box != null and _pvp_timer_box.visible and GameState.pvp_time_left <= 10.0:
		_pvp_timer_box.modulate.a = 0.72 + sin(_reticle_time * 12.0) * 0.28
	elif _pvp_timer_box != null:
		_pvp_timer_box.modulate.a = 1.0

	# Smoothly fade weapon switch bar when player moves behind it
	if _slot_frame != null:
		var wb_op: float = float(SettingsManager.get_layout_item("weapon_bar").get("opacity", 1.0))
		var target_wb_a: float = wb_op
		if GameState.phase == "PLAYING" and not _layout_editor_open:
			var wb_rect: Rect2 = _get_layout_rect("weapon_bar").grow(12.0)
			if wb_rect.has_point(_player_screen_pos):
				target_wb_a = wb_op * 0.34
		_slot_frame.modulate.a = lerpf(_slot_frame.modulate.a, target_wb_a, minf(1.0, delta * 12.0))

	# Balanced LEFT + RIGHT selection hover arrows (centered vertically + slight +2.0px downward nudge)
	var modal_open: bool = _options_open or _layout_editor_open or _mp_root.visible or _lobby_root.visible or _custom_root.visible or (_about_root != null and _about_root.visible) or _waiting_rebind_action != ""
	var arrow_phase: bool = (GameState.phase == "TITLE" or GameState.phase == "PAUSED" or GameState.phase == "GAME_OVER" or GameState.phase == "VICTORY") and not modal_open
	var show_arrows: bool = (not _is_android_ui()) and arrow_phase and _menu_target_btn != null and is_instance_valid(_menu_target_btn) and _menu_target_btn.is_visible_in_tree()
	_menu_arrow_left.visible = show_arrows
	_menu_arrow_right.visible = show_arrows
	if show_arrows:
		var r: Rect2 = _menu_target_btn.get_global_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			var bob: float = sin(_arrow_t * 7.0) * 2.2
			var cy: float = r.position.y + r.size.y * 0.5 + 2.0 - _menu_arrow_right.size.y * 0.5
			var left_pos := Vector2(r.position.x - _menu_arrow_left.size.x - 6.0 - bob, cy)
			var right_pos := Vector2(r.position.x + r.size.x + 6.0 + bob, cy)
			if not _arrow_placed:
				_menu_arrow_left.position = left_pos
				_menu_arrow_right.position = right_pos
				_arrow_placed = true
			else:
				_menu_arrow_left.position = _menu_arrow_left.position.lerp(left_pos, minf(1.0, delta * 18.0))
				_menu_arrow_right.position = _menu_arrow_right.position.lerp(right_pos, minf(1.0, delta * 18.0))

	var melee_cooling_ring: bool = (GameState.active_slot == 2 and GameState.is_melee_cooling)
	if _reload_ring != null:
		var show_ring: bool = (GameState.is_reloading or melee_cooling_ring) and GameState.phase == "PLAYING"
		_reload_ring.visible = show_ring
		if show_ring:
			_reload_ring.position = Vector2(8 + GameState.active_slot * 44, 0)
			_reload_ring.queue_redraw()

	var show_reticle: bool = (not _is_android_ui()) and GameState.phase == "PLAYING" and not GameState.is_touch_ui() and not _options_open and not _layout_editor_open
	_crosshair.visible = show_reticle
	_hit_marker.visible = show_reticle and _hit_marker_timer > 0.0
	_reticle_reload_bg.visible = show_reticle and (GameState.is_reloading or melee_cooling_ring)
	if show_reticle:
		var mp: Vector2 = get_viewport().get_mouse_position()
		_crosshair.position = mp - _crosshair.pivot_offset
		_crosshair.texture = AssetCatalog.get_aim_icon_tex(_cur_aim_wid, _reticle_fire_flash > 0.0)
		var base_s: float = 1.0 + _reticle_recoil * 0.42
		if _cur_aim_wid == "launcher":
			base_s += sin(_reticle_time * 5.0) * 0.08
			_crosshair.rotation = _reticle_time * 1.1 if GameState.is_reloading else sin(_reticle_time * 2.0) * 0.08
		elif GameState.is_reloading:
			_crosshair.rotation += delta * 5.0
		else:
			_crosshair.rotation = 0.0
		_crosshair.scale = Vector2(base_s, base_s)
		_crosshair.modulate = Color("#ffd982") if _cur_aim_wid == "launcher" else Color("#fff7ec")
		if _hit_marker.visible:
			_hit_marker.position = mp - _hit_marker.pivot_offset
			var hs: float = 0.85 + _hit_marker_timer * 2.2
			_hit_marker.scale = Vector2(hs, hs)
		if _reticle_reload_bg.visible:
			_reticle_reload_bg.position = mp + Vector2(-12, 16)
			var r_prog: float = GameState.melee_cd_progress if melee_cooling_ring else GameState.reload_progress
			_reticle_reload_fill.color = Color("#ff9d6e") if melee_cooling_ring else Color("#ffd982")
			_reticle_reload_fill.size.x = 22.0 * clampf(r_prog, 0.0, 1.0)
	if show_reticle != _last_mouse_hidden:
		_last_mouse_hidden = show_reticle
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if show_reticle else Input.MOUSE_MODE_VISIBLE

func _update_pvp_player_cards() -> void:
	if _pvp_cards_root == null:
		return
	var active: bool = GameState.is_pvp_mode and (GameState.phase == "PLAYING" or GameState.phase == "PAUSED" or GameState.phase == "DIALOGUE")
	_pvp_cards_root.visible = active
	if not active:
		return

	# Remove cards for disconnected/quit players immediately
	var to_remove: Array[int] = []
	for pid_k in _pvp_cards.keys():
		if not NetworkManager.peer_info.has(pid_k):
			to_remove.append(int(pid_k))
	for rm_id in to_remove:
		var entry: Dictionary = _pvp_cards[rm_id]
		var p_node: Control = entry["panel"] as Control
		if p_node != null and is_instance_valid(p_node):
			p_node.queue_free()
		_pvp_cards.erase(rm_id)

	# Gather & sort active players (highest kills first, then fewer deaths, then peer_id)
	var rows: Array = []
	for pid_k in NetworkManager.peer_info.keys():
		var pid: int = int(pid_k)
		var sd: Dictionary = GameState.pvp_scores.get(pid, {"kills": 0, "deaths": 0})
		rows.append({"pid": pid, "kills": int(sd.get("kills", 0)), "deaths": int(sd.get("deaths", 0))})
	rows.sort_custom(func(a, b):
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		if int(a["deaths"]) != int(b["deaths"]):
			return int(a["deaths"]) < int(b["deaths"])
		return int(a["pid"]) < int(b["pid"])
	)

	var local_pid: int = NetworkManager.get_local_peer_id()
	var card_h: float = 19.0 if rows.size() <= 7 else 16.0
	var card_gap: float = 3.0 if rows.size() <= 7 else 2.0
	var row_stride: float = card_h + card_gap

	for idx in range(rows.size()):
		var row_d: Dictionary = rows[idx]
		var pid: int = int(row_d["pid"])
		var k_count: int = int(row_d["kills"])
		var info: Dictionary = NetworkManager.peer_info.get(pid, {})
		var hid: String = str(info.get("hero", "fox"))
		var h: Dictionary = GameState.HEROES.get(hid, GameState.HEROES["fox"])
		var col: Color = GameState.get_player_color(int(info.get("color_idx", 0)))
		var is_leader: bool = (idx == 0 and k_count > 0)
		var is_me: bool = (pid == local_pid)

		if not _pvp_cards.has(pid):
			var panel: PanelContainer = _make_rect_panel(Color(0.20, 0.16, 0.25, 0.80), Color("#ffd982") if is_leader else (Color("#6dd1b8") if is_me else Color("#4b3c56")), 1)
			panel.size = Vector2(132, card_h)
			panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 4)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var av := TextureRect.new()
			av.custom_minimum_size = Vector2(14, 14)
			av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			av.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			hb.add_child(av)
			var nm := UiTheme.make_label("", 7, col)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.clip_text = true
			nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hb.add_child(nm)
			var kl := UiTheme.make_label("0", 7, Color("#ffd982"))
			kl.custom_minimum_size = Vector2(20, 14)
			kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hb.add_child(kl)
			panel.add_child(hb)
			panel.position = Vector2(0, float(idx) * row_stride)
			_pvp_cards_root.add_child(panel)
			_pvp_cards[pid] = {"panel": panel, "avatar": av, "name": nm, "kills": kl, "target_y": float(idx) * row_stride}

		var card: Dictionary = _pvp_cards[pid]
		var c_panel: PanelContainer = card["panel"] as PanelContainer
		c_panel.size = Vector2(132, card_h)
		var sb: StyleBoxFlat = c_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = Color("#ffd982") if is_leader else (Color("#6dd1b8") if is_me else Color("#4b3c56"))
			sb.bg_color = Color(0.32, 0.25, 0.30, 0.88) if is_leader else (Color(0.20, 0.24, 0.32, 0.86) if is_me else Color(0.18, 0.14, 0.23, 0.78))
		var c_av: TextureRect = card["avatar"] as TextureRect
		c_av.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h["row"]), 24)
		c_av.modulate = col
		var c_nm: Label = card["name"] as Label
		c_nm.text = str(info.get("name", "P%d" % pid)).to_upper()
		c_nm.add_theme_color_override("font_color", col)
		var c_kl: Label = card["kills"] as Label
		c_kl.text = str(k_count)
		c_kl.add_theme_color_override("font_color", Color("#ffd982") if is_leader else Color("#fff7ec"))

		# Smooth animated reorder when ranking changes!
		var new_y: float = float(idx) * row_stride
		if absf(float(card["target_y"]) - new_y) > 0.5:
			card["target_y"] = new_y
			var tw: Tween = create_tween()
			tw.set_trans(Tween.TRANS_CUBIC)
			tw.set_ease(Tween.EASE_OUT)
			tw.tween_property(c_panel, "position:y", new_y, 0.22)

func show_dialogue(speaker: String, title: String, row: int, text: String, actions: Array) -> void:
	_dlg_portrait.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 2, row, 24)
	_dlg_speaker.text = "%s · %s" % [speaker.to_upper(), title.to_upper()]
	_dlg_text.text = text.to_upper()
	for ch in _dlg_buttons.get_children():
		ch.queue_free()
	for a in actions:
		var b := Button.new()
		b.text = str(a["label"]).to_upper()
		b.disabled = bool(a.get("disabled", false))
		b.custom_minimum_size = Vector2(72, 26)
		UiTheme.style_button(b, bool(a.get("primary", false)), 7)
		var aid: String = str(a["id"])
		b.pressed.connect(func(): emit_signal("dialogue_action", aid))
		_dlg_buttons.add_child(b)
	_dialogue_root.visible = true

func hide_dialogue() -> void:
	if _dialogue_root != null:
		_dialogue_root.visible = false

func set_prompt(text: String) -> void:
	_interact_btn.visible = text != "" and GameState.phase == "PLAYING"
	_interact_btn.text = text.to_upper()

func set_boss_bar(boss_name: String, hp: int, max_hp: int) -> void:
	if max_hp <= 0:
		_boss_box.visible = false
		return
	_boss_box.visible = true
	_boss_name.text = "%s %d/%d" % [boss_name.to_upper(), hp, max_hp]
	_boss_fill.size.x = 172.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0)

func set_wave_banner(text: String) -> void:
	_wave_label.text = text.to_upper()

func update_radar(blips: Array) -> void:
	_radar_blips = blips
	_radar_canvas.queue_redraw()

func _draw_radar() -> void:
	var sz: Vector2 = _radar_canvas.size
	var pad: float = 8.0
	var inner: Vector2 = sz - Vector2(pad * 2.0, pad * 2.0)
	for b in _radar_blips:
		var pos := Vector2(pad + float(b["nx"]) * inner.x, pad + float(b["ny"]) * inner.y)
		var t: String = str(b["type"])
		if t == "player":
			_radar_canvas.draw_circle(pos, 2.8, Color("#382b3e"))
			_radar_canvas.draw_circle(pos, 1.8, Color.WHITE)
		elif t == "home":
			_radar_canvas.draw_rect(Rect2(pos - Vector2(2.5, 2.5), Vector2(5, 5)), Color("#6dd1b8"))
		elif t == "npc":
			_radar_canvas.draw_circle(pos, 1.8, Color("#6dd1b8"))
		elif t == "weapon":
			_radar_canvas.draw_rect(Rect2(pos - Vector2(1.4, 1.4), Vector2(2.8, 2.8)), Color("#a1b6f5"))
		elif t == "medkit":
			_radar_canvas.draw_rect(Rect2(pos - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#6dd1b8"))
		elif t == "boss":
			_radar_canvas.draw_circle(pos, 3.0, Color("#c4533d"))
		else:
			_radar_canvas.draw_circle(pos, 1.5, Color("#c4533d"))

func refresh() -> void:
	var ph: String = GameState.phase
	if ph != "PLAYING":
		_reset_touch_sticks()
	_title_root.visible = ph == "TITLE" and not _layout_editor_open
	_hud_root.visible = _layout_editor_open or ph == "PLAYING" or ph == "DIALOGUE" or ph == "PAUSED"
	_pause_root.visible = ph == "PAUSED" and not _layout_editor_open
	_end_root.visible = ph == "GAME_OVER" or ph == "VICTORY"
	_pvp_end_root.visible = ph == "PVP_END"
	_touch_root.visible = _layout_editor_open or (ph == "PLAYING" and GameState.is_touch_ui())
	if _pvp_timer_box != null:
		_pvp_timer_box.visible = GameState.is_pvp_mode and (ph == "PLAYING" or ph == "PAUSED")
	if ph != "DIALOGUE":
		_dialogue_root.visible = false
	if ph == "PAUSED":
		_refresh_pause_controls()
	if ph != _last_phase:
		_last_phase = ph
		_arrow_placed = false
		if _is_android_ui():
			_apply_android_responsive_ui()
		if ph == "TITLE":
			_menu_target_btn = _title_default_btn
		elif ph == "PAUSED":
			_menu_target_btn = _pause_default_btn
			_pop_open(_pause_box)
		elif ph == "GAME_OVER":
			_menu_target_btn = _end_default_btn
			_pop_open(_end_box)
		elif ph == "VICTORY":
			_menu_target_btn = _end_again_btn
			_pop_open(_end_box)
		elif ph == "PVP_END":
			_pop_open(_pvp_end_box)

	if _title_profile_btn != null:
		var h: Dictionary = GameState.HEROES.get(GameState.selected_hero, GameState.HEROES["fox"])
		_title_profile_btn.text = GameState.player_name.to_upper()
		_title_profile_btn.icon = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h["row"]), 24)
		_title_profile_btn.expand_icon = true
		_title_profile_btn.add_theme_color_override("font_color", GameState.get_player_color())

	if _map_btn != null:
		_map_btn.text = "MAP: %s" % str(GameState.get_active_map()["name"]).to_upper()

	var pct: float = clampf(float(GameState.hp) / maxf(1.0, float(GameState.max_hp)), 0.0, 1.0)
	_hp_fill.size.x = 90.0 * pct
	_hp_label.text = "%d%%" % int(round(pct * 100.0))
	_hp_label.add_theme_color_override("font_color", Color("#fff7ec"))
	_stamina_fill.size.x = 90.0 * clampf(GameState.stamina / maxf(1.0, GameState.max_stamina), 0.0, 1.0)

	if GameState.is_pvp_mode:
		# Hide old left-side score labels — replaced by animated sorted player cards!
		_kills_row_sp.visible = false
		_stats_label.visible = false
		_quest_label.visible = false
	else:
		_kills_row_sp.visible = true
		_stats_label.visible = true
		_quest_label.visible = true
		_kills_label.text = "%d" % GameState.kills
		_stats_label.text = "%dG · W%d/%d" % [GameState.coins, GameState.wave, GameState.max_waves]
		match GameState.quest_state:
			"available": _quest_label.text = "BOUNTY: BRAMBLE"
			"active": _quest_label.text = "BOUNTY: %d/%d" % [GameState.quest_progress, GameState.quest_target]
			"ready": _quest_label.text = "TURN IN BOUNTY!"
			_: _quest_label.text = ""

	_update_pvp_player_cards()

	# Update pooled 3-slot square weapon hotbar & tilted icons in-place (never destroy buttons mid-tap!)
	for i in range(mini(3, _weapon_slot_btns.size())):
		var b: Button = _weapon_slot_btns[i]
		var wic: TextureRect = _weapon_slot_icons[i] if i < _weapon_slot_icons.size() else null
		var wid: String = GameState.loadout[i]
		var warn_active: bool = (i == _slot_warn_idx and _slot_warn_timer > 0.0)
		if wid != "":
			var wtex: Texture2D = AssetCatalog.get_weapon_tex(wid)
			if wic != null:
				if wic.texture != wtex:
					wic.texture = wtex
				wic.visible = true
			if b.text != "":
				b.text = ""
		else:
			if wic != null:
				wic.texture = null
				wic.visible = false
			var want_txt: String = "!" if warn_active else "-"
			if b.text != want_txt:
				b.text = want_txt
		_set_btn_active_if_changed(b, i == GameState.active_slot, 7)
		b.modulate = Color(1.0, 0.55, 0.50, 1.0) if warn_active else Color.WHITE

	if _reload_ring != null:
		_reload_ring.position = Vector2(8 + GameState.active_slot * 44, 0)

	var active_wid: String = GameState.get_active_weapon_id()
	var w: Dictionary = AssetCatalog.get_weapon_data(active_wid)
	if _weapon_name_label != null:
		_weapon_name_label.text = str(w.get("name", active_wid)).to_upper()
	var at: String = str(w["ammo_type"])
	if at == "none":
		_weapon_ammo_icon.visible = false
		_weapon_info_label.text = "MELEE"
		_weapon_info_label.add_theme_color_override("font_color", Color("#ffd982"))
	elif GameState.is_slot_empty_ammo(GameState.active_slot):
		_weapon_ammo_icon.visible = true
		_weapon_ammo_icon.texture = AssetCatalog.get_ammo_icon_tex(at)
		_weapon_info_label.text = "EMPTY"
		_weapon_info_label.add_theme_color_override("font_color", Color("#f27262"))
	else:
		_weapon_ammo_icon.visible = true
		_weapon_ammo_icon.texture = AssetCatalog.get_ammo_icon_tex(at)
		_weapon_info_label.text = "%d/%d" % [GameState.get_active_mag(), GameState.get_active_reserve()]
		_weapon_info_label.add_theme_color_override("font_color", Color("#ffd982"))

	if ph == "GAME_OVER" or ph == "VICTORY":
		_end_title.text = "OUTPOST SAVED!" if ph == "VICTORY" else "DOWN IN DUNES"
		_end_cause.text = ("CAUSE: %s" % GameState.last_damage_source.to_upper()) if (ph == "GAME_OVER" and GameState.last_damage_source != "") else ""
		_end_stats.text = "SCORE: %d  BEST: %d\nKILLS: %d  W: %d/%d" % [GameState.score, GameState.high_score, GameState.kills, GameState.wave, GameState.max_waves]
		_respawn_btn.visible = ph == "GAME_OVER"

	if ph == "PVP_END":
		var roster: Array = GameState.pvp_final_roster
		if roster.is_empty():
			for pid_k in GameState.pvp_scores.keys():
				var pid_i: int = int(pid_k)
				var inf: Dictionary = NetworkManager.peer_info.get(pid_i, {})
				var sd: Dictionary = GameState.pvp_scores[pid_k]
				roster.append({"pid": pid_i, "name": str(inf.get("name", "P%d" % pid_i)), "hero": str(inf.get("hero", "fox")), "color_idx": int(inf.get("color_idx", 0)), "kills": int(sd["kills"]), "deaths": int(sd["deaths"])})
			roster.sort_custom(func(a, b):
				if int(a["kills"]) != int(b["kills"]):
					return int(a["kills"]) > int(b["kills"])
				return int(a["deaths"]) < int(b["deaths"])
			)

		var win_pid: int = GameState.pvp_winner_peer
		var w_info := {"name": "DRAW", "hero": "fox", "color_idx": 0}
		if win_pid > 0:
			for e in roster:
				if int(e["pid"]) == win_pid:
					w_info = e
					break
			var wh: Dictionary = GameState.HEROES.get(str(w_info["hero"]), GameState.HEROES["fox"])
			_pvp_end_winner_avatar.visible = true
			_pvp_end_winner_avatar.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(wh["row"]), 24)
			_pvp_end_winner_avatar.modulate = GameState.get_player_color(int(w_info["color_idx"]))
			_pvp_end_title.text = "WINNER: %s" % str(w_info["name"]).to_upper()
		else:
			_pvp_end_winner_avatar.visible = false
			_pvp_end_title.text = "MATCH DRAW!"
		_pvp_end_reason.text = GameState.pvp_end_reason if GameState.pvp_end_reason != "" else "MATCH COMPLETE"

		_pvp_rematch_btn.visible = NetworkManager.is_host
		_pvp_lobby_btn.visible = NetworkManager.is_host
		_pvp_end_wait_lbl.visible = not NetworkManager.is_host

		for ch in _pvp_end_list.get_children():
			ch.queue_free()
		for r_idx in range(roster.size()):
			var entry: Dictionary = roster[r_idx]
			var pid2: int = int(entry["pid"])
			var is_w: bool = (pid2 == win_pid)
			var h2: Dictionary = GameState.HEROES.get(str(entry.get("hero", "fox")), GameState.HEROES["fox"])
			var col2: Color = GameState.get_player_color(int(entry.get("color_idx", 0)))
			var row_bg := Color("#543d32") if is_w else Color(0.24, 0.22, 0.34, 0.88)
			var row_bd := Color("#ffd982") if is_w else Color("#4a3b52")
			var card := _make_rect_panel(row_bg, row_bd, 2 if is_w else 1)
			var r_hb := HBoxContainer.new()
			r_hb.add_theme_constant_override("separation", 8)
			var rank_lbl := UiTheme.make_label("#%d" % (r_idx + 1), 8, Color("#ffd982") if is_w else Color("#c3c6e9"))
			rank_lbl.custom_minimum_size = Vector2(28, 22)
			rank_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			r_hb.add_child(rank_lbl)
			var ic := TextureRect.new()
			ic.texture = AssetCatalog.make_icon_tex(AssetCatalog.PLAYERS_TEX, 0, int(h2["row"]), 24)
			ic.custom_minimum_size = Vector2(22, 22)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.modulate = col2
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r_hb.add_child(ic)
			var nl2 := UiTheme.make_label(str(entry.get("name", "P%d" % pid2)).to_upper(), 8, col2)
			nl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			r_hb.add_child(nl2)
			var sl2 := UiTheme.make_label("K:%d  D:%d" % [int(entry["kills"]), int(entry["deaths"])], 8, Color("#ffd982") if is_w else Color("#fff7ec"))
			sl2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			r_hb.add_child(sl2)
			card.add_child(r_hb)
			_pvp_end_list.add_child(card)
