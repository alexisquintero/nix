-- Auto-close macOS's "Sign in to Microsoft Outlook with single sign-on" popup
-- ("You cannot access this right now").
--
-- The popup belongs to AppSSOAgent (com.apple.AppSSOAgent, app name
-- "Single Sign-On"), not Outlook. It has no titlebar buttons, so win:close()
-- doesn't work; instead we press the "Close" button at the bottom of the
-- window. Its web content loads after the window appears, so we retry for a
-- while. It's usually created before Hammerspoon loads, so existing windows are
-- checked on start too.

local windowfilter = require("hs.window.filter")
local axuielement = require("hs.axuielement")

local M = {}

local HEADER = "Sign in to Microsoft Outlook with single sign-on"
local RETRY_INTERVAL = 0.5
local RETRY_COUNT = 20

-- The "Close" button of the popup, or nil if win isn't (yet) the popup.
local function closeButton(win)
  local el = axuielement.windowElement(win)
  if not el then return nil end
  local isPopup, button = false, nil
  local function walk(e, depth)
    if depth > 16 or (isPopup and button) then return end
    local role = e:attributeValue("AXRole")
    if role == "AXStaticText" and e:attributeValue("AXValue") == HEADER then
      isPopup = true
    elseif role == "AXButton" and e:attributeValue("AXDescription") == "Close" then
      button = e
    end
    for _, child in ipairs(e:attributeValue("AXChildren") or {}) do walk(child, depth + 1) end
  end
  walk(el, 0)
  return isPopup and button or nil
end

local function closeWhenReady(win, attempt)
  attempt = attempt or 1
  local button = closeButton(win)
  if button then
    button:performAction("AXPress")
  elseif attempt < RETRY_COUNT then
    hs.timer.doAfter(RETRY_INTERVAL, function() closeWhenReady(win, attempt + 1) end)
  end
end

function M.start()
  M.filter = windowfilter.new(false):setAppFilter("Single Sign-On", { allowRoles = "*" })
  M.filter:subscribe({ windowfilter.windowCreated, windowfilter.windowVisible }, function(win)
    closeWhenReady(win)
  end)

  for _, win in ipairs(M.filter:getWindows()) do closeWhenReady(win) end
end

return M
