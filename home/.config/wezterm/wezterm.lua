local wezterm = require("wezterm")

local config = wezterm.config_builder()

config.color_scheme = "rose-pine-moon"
-- List the CJK font explicitly: otherwise Chinese falls back to a system font
-- that is looked up asynchronously after every config reload (including the
-- focus-change override below), showing tofu boxes until it resolves.
config.font = wezterm.font_with_fallback({ "Hack Nerd Font", "PingFang SC" })
config.font_size = 15.0
config.window_background_opacity = 0.8
config.macos_window_background_blur = 50
config.hide_tab_bar_if_only_one_tab = true
config.window_decorations = "RESIZE"

-- Lightly dim the text of unfocused windows: enough to tell which window has
-- focus, while keeping unfocused windows readable (e.g. on another monitor).
local UNFOCUSED_FOREGROUND_TEXT_HSB = { hue = 1.0, saturation = 0.7, brightness = 0.75 }

-- get_config_overrides() hands back a copy, so the current value is never the
-- same table we last stored; compare the fields instead of the identity.
local function same_text_hsb(actual, expected)
	if actual == nil or expected == nil then
		return actual == expected
	end
	return actual.hue == expected.hue
		and actual.saturation == expected.saturation
		and actual.brightness == expected.brightness
end

wezterm.on("window-focus-changed", function(window)
	local overrides = window:get_config_overrides() or {}
	local text_hsb
	if not window:is_focused() then
		text_hsb = UNFOCUSED_FOREGROUND_TEXT_HSB
	end

	-- Only write when the value actually changes; a redundant
	-- set_config_overrides() call would trigger another config reload.
	if same_text_hsb(overrides.foreground_text_hsb, text_hsb) then
		return
	end

	overrides.foreground_text_hsb = text_hsb
	window:set_config_overrides(overrides)
end)

return config
