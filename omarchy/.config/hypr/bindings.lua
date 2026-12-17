-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Terminal launcher on SUPER + RETURN:
--   Tap: open default shell immediately (via ~/.local/bin/shell-profile)
--   Hold (~280ms): open shell picker submap (F=Fish, N=Nushell, B=Bash, Enter=Default, Esc=Cancel)
hl.unbind("SUPER + RETURN")

local term_pressed = false
local term_picker_open = false
local term_press_gen = 0
local term_hold_timer = nil
local term_cancel_timer = nil
local term_notify = nil

local function close_term_picker()
  term_picker_open = false
  if term_cancel_timer then
    term_cancel_timer:set_enabled(false)
    term_cancel_timer = nil
  end
  if term_notify and term_notify:is_alive() then
    term_notify:dismiss()
  end
  term_notify = nil
  if hl.get_current_submap() == "terminal-shell" then
    hl.dispatch(hl.dsp.submap("reset"))
  end
end

local function launch_shell(shell)
  close_term_picker()
  if shell then
    hl.exec_cmd("omarchy-launch-terminal " .. shell)
  else
    hl.exec_cmd("omarchy-launch-terminal")
  end
end

hl.define_submap("terminal-shell", function()
  hl.bind("F", function() launch_shell("fish") end, { ignore_mods = true, description = "Terminal (Fish)" })
  hl.bind("N", function() launch_shell("nu") end, { ignore_mods = true, description = "Terminal (Nushell)" })
  hl.bind("B", function() launch_shell("bash") end, { ignore_mods = true, description = "Terminal (Bash)" })
  hl.bind("RETURN", function() launch_shell(nil) end, { ignore_mods = true, description = "Terminal (Default)" })
  hl.bind("ESCAPE", close_term_picker, { ignore_mods = true, description = "Cancel terminal picker" })
  hl.bind("Q", close_term_picker, { ignore_mods = true, description = "Cancel terminal picker" })
end)

o.bind("SUPER + RETURN", "Terminal (tap: default, hold: F/N/B)", function()
  term_pressed = true
  term_picker_open = false
  term_press_gen = term_press_gen + 1
  local gen = term_press_gen

  if term_hold_timer then
    term_hold_timer:set_enabled(false)
    term_hold_timer = nil
  end

  term_hold_timer = hl.timer(function()
    term_hold_timer = nil
    if not term_pressed or term_press_gen ~= gen then
      return
    end
    term_pressed = false
    term_picker_open = true
    hl.dispatch(hl.dsp.submap("terminal-shell"))
    term_notify = hl.notification.create({
      text = "Terminal: [F] Fish · [N] Nushell · [B] Bash · [Esc] Cancel",
      timeout = 5000,
    })
    if term_cancel_timer then
      term_cancel_timer:set_enabled(false)
    end
    term_cancel_timer = hl.timer(function()
      term_cancel_timer = nil
      if term_picker_open then
        close_term_picker()
      end
    end, { timeout = 5000, type = "oneshot" })
  end, { timeout = 280, type = "oneshot" })
end)

hl.bind("SUPER + RETURN", function()
  if not term_pressed then
    return
  end
  term_pressed = false
  if term_hold_timer then
    term_hold_timer:set_enabled(false)
    term_hold_timer = nil
  end
  if not term_picker_open then
    hl.exec_cmd("omarchy-launch-terminal")
  end
end, { release = true, transparent = true, ignore_mods = true, non_consuming = true })
