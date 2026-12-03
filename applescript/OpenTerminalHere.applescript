-- GENERATED FILE: DO NOT EDIT DIRECTLY.
-- Edit 'applescript/OpenTerminalHere.base.applescript' and files under 'applescript/terminals/'.

use scripting additions

property appTitle : "Open Terminal Here"

on run
	my ensureMenuBarHelperRunning()
	my openTerminalForFinderContext(missing value)
end run

on reopen
	my openTerminalForFinderContext(missing value)
end reopen

on open inputItems
	my openTerminalForFinderContext(inputItems)
end open

on openTerminalForFinderContext(inputItems)
	my ensureMenuBarHelperRunning()
	try
		set targetPath to my resolveTargetPath(inputItems)
		if targetPath is missing value or targetPath is "" then return
		my launchTerminal(targetPath)
	on error
		return
	end try
end openTerminalForFinderContext

on resolveTargetPath(inputItems)
	set pathFromOpenEvent to my pathFromInputItems(inputItems)
	if pathFromOpenEvent is not missing value then return pathFromOpenEvent

	try
		return my resolvePathFromFinder()
	on error
		error "Open a Finder window and try again."
	end try
end resolveTargetPath

on resolvePathFromFinder()
	tell application "Finder"
		if not (exists window 1) then error "Open a Finder window and try again."

		set selectedItems to selection
		if (count of selectedItems) > 0 then
			set firstSelection to item 1 of selectedItems
			set selectedPath to POSIX path of (firstSelection as alias)
			set resolvedSelection to my directoryForSelection(selectedPath)
			if resolvedSelection is not missing value then return resolvedSelection
		end if

		set currentTarget to (target of front window) as alias
		return POSIX path of currentTarget
	end tell
end resolvePathFromFinder

on directoryForSelection(candidatePath)
	if candidatePath is "" then return missing value
	if my isBundlePath(candidatePath) then return missing value
	return my directoryForPath(candidatePath)
end directoryForSelection

on isBundlePath(candidatePath)
	set trimmedPath to candidatePath
	if trimmedPath ends with "/" then set trimmedPath to text 1 thru -2 of trimmedPath
	set bundleSuffixes to {".app", ".bundle", ".framework", ".pkg", ".plugin", ".kext", ".xpc", ".appex"}
	repeat with suffix in bundleSuffixes
		if trimmedPath ends with suffix then return true
	end repeat
	return false
end isBundlePath

on pathFromInputItems(inputItems)
	if inputItems is missing value then return missing value
	if (count of inputItems) is 0 then return missing value

	try
		set firstAlias to item 1 of inputItems as alias
		return my directoryForPath(POSIX path of firstAlias)
	on error
		return missing value
	end try
end pathFromInputItems

on directoryForPath(candidatePath)
	if candidatePath is "" then error "Finder returned an empty path."

	set quotedPath to quoted form of candidatePath
	set checkResult to do shell script "if [ -d " & quotedPath & " ]; then echo dir; else echo file; fi"
	if checkResult is "dir" then return candidatePath
	return do shell script "dirname " & quotedPath
end directoryForPath

on ensureMenuBarHelperRunning()
	try
		set mePath to POSIX path of (path to me)
		set helperPath to mePath & "Contents/Library/LoginItems/iTermPortalMenu.app"
		do shell script "if [ -d " & quoted form of helperPath & " ]; then open -gj " & quoted form of helperPath & "; fi"
	end try
end ensureMenuBarHelperRunning

on resolvePreferredTerminal()
	try
		set settingsPath to POSIX path of (path to home folder) & "Library/Application Support/iTermPortal/terminal_choice.txt"
		set preferredTerminal to do shell script "if [ -f " & quoted form of settingsPath & " ]; then /usr/bin/head -n 1 " & quoted form of settingsPath & "; fi"
		if preferredTerminal is not "" then return preferredTerminal
	on error
		-- Fallback below.
	end try
	return "Terminal"
end resolvePreferredTerminal

on resolveOpenMode()
	try
		set settingsPath to POSIX path of (path to home folder) & "Library/Application Support/iTermPortal/open_mode.txt"
		set openMode to do shell script "if [ -f " & quoted form of settingsPath & " ]; then /usr/bin/head -n 1 " & quoted form of settingsPath & "; fi"
		if openMode is "new_terminal" then return "new_terminal"
		if openMode is "new_window" then return "new_window"
		if openMode is "new_tab" then return "new_tab"
	on error
		-- Fallback below.
	end try
	return "new_window"
end resolveOpenMode

on launchTerminal(targetPath)
	set preferredTerminal to my resolvePreferredTerminal()
	set openMode to my resolveOpenMode()

	if preferredTerminal is "iTerm" or preferredTerminal is "iTerm2" then
		my launchITerm2(targetPath, openMode)
		return
	end if

	if preferredTerminal is "Terminal" then
		my launchTerminalApp(targetPath, openMode)
		return
	end if

	if preferredTerminal is "Ghostty" then
		my launchGhostty(targetPath, openMode)
		return
	end if

	if preferredTerminal is "Warp" then
		my launchWarp(targetPath, openMode)
		return
	end if

	if preferredTerminal is "Rex" then
		my launchRex(targetPath, openMode)
		return
	end if

	my launchFallbackTerminal(preferredTerminal, targetPath, openMode)
end launchTerminal

on launchFallbackTerminal(preferredTerminal, targetPath, openMode)
	try
		if openMode is "new_terminal" then
			do shell script "open -na " & quoted form of preferredTerminal & " " & quoted form of targetPath
		else
			do shell script "open -a " & quoted form of preferredTerminal & " " & quoted form of targetPath
		end if
	on error
		do shell script "open -a Terminal " & quoted form of targetPath
	end try
end launchFallbackTerminal

on launchNewWindow(appName, targetPath)
	try
		do shell script "open -a " & quoted form of appName & " " & quoted form of targetPath
	on error
		my launchFallbackTerminal(appName, targetPath, "new_window")
	end try
end launchNewWindow

-- >>> ITerm2.applescript
on launchITerm2(targetPath, openMode)
	if openMode is "new_tab" then
		my launchITerm2NewTab(targetPath)
	else if openMode is "new_window" then
		my launchITerm2NewWindow(targetPath)
	else
		my launchITerm2NewTerminal(targetPath)
	end if
end launchITerm2

on launchITerm2NewTerminal(targetPath)
	-- Best-effort: ask macOS to launch a brand new iTerm2 instance.
	-- iTerm2 ignores this unless "Allow multiple instances" is enabled in its settings,
	-- in which case a second process starts. We then drive the frontmost instance
	-- to create a window cd'd into the target directory.
	try
		do shell script "open -n -a iTerm"
		delay 0.5
	end try
	my launchITerm2NewWindow(targetPath)
end launchITerm2NewTerminal

on launchITerm2NewWindow(targetPath)
	set cdCommand to "cd " & quoted form of targetPath
	try
		set scriptSource to "tell application \"iTerm\"" & return & ¬
			"activate" & return & ¬
			"set newWindow to (create window with default profile)" & return & ¬
			"tell current session of newWindow" & return & ¬
			"write text " & quote & cdCommand & quote & return & ¬
			"end tell" & return & ¬
			"end tell"
		run script scriptSource
	on error
		my launchFallbackTerminal("iTerm", targetPath, "new_window")
	end try
end launchITerm2NewWindow

on launchITerm2NewTab(targetPath)
	set cdCommand to "cd " & quoted form of targetPath
	try
		set scriptSource to "tell application \"iTerm\"" & return & ¬
			"activate" & return & ¬
			"if (count of windows) = 0 then" & return & ¬
			"create window with default profile" & return & ¬
			"else" & return & ¬
			"tell current window" & return & ¬
			"create tab with default profile" & return & ¬
			"end tell" & return & ¬
			"end if" & return & ¬
			"tell current session of current window" & return & ¬
			"write text " & quote & cdCommand & quote & return & ¬
			"end tell" & return & ¬
			"end tell"
		run script scriptSource
	on error
		my launchFallbackTerminal("iTerm", targetPath, "new_tab")
	end try
end launchITerm2NewTab

-- >>> Terminal.applescript
on launchTerminalApp(targetPath, openMode)
	if openMode is "new_tab" then
		my launchTerminalAppNewTab(targetPath)
	else if openMode is "new_window" then
		my launchTerminalAppNewWindow(targetPath)
	else
		my launchTerminalAppNewTerminal(targetPath)
	end if
end launchTerminalApp

on launchTerminalAppNewWindow(targetPath)
	set cdCommand to "cd " & quoted form of targetPath
	try
		tell application "Terminal"
			activate
			do script cdCommand
		end tell
	on error
		do shell script "open -a Terminal " & quoted form of targetPath
	end try
end launchTerminalAppNewWindow

on launchTerminalAppNewTerminal(targetPath)
	try
		do shell script "open -na Terminal " & quoted form of targetPath
	on error
		do shell script "open -a Terminal " & quoted form of targetPath
	end try
end launchTerminalAppNewTerminal

on launchTerminalAppNewTab(targetPath)
	set cdCommand to "cd " & quoted form of targetPath
	try
		tell application "Terminal" to activate

		if (my countTerminalWindows()) is 0 then
			tell application "Terminal" to do script cdCommand
			return
		end if

		if not my hasAccessibilityPermission() then
			my promptForAccessibilityPermission()
			do shell script "open -a Terminal " & quoted form of targetPath
			return
		end if

		tell application "System Events"
			tell process "Terminal" to set frontmost to true
		end tell
		delay 0.12
		tell application "System Events"
			tell process "Terminal" to keystroke "t" using command down
		end tell
		delay 0.35
		tell application "Terminal"
			do script cdCommand in front window
		end tell
	on error
		do shell script "open -a Terminal " & quoted form of targetPath
	end try
end launchTerminalAppNewTab

on countTerminalWindows()
	try
		tell application "Terminal"
			return count of windows
		end tell
	on error
		return 0
	end try
end countTerminalWindows

on hasAccessibilityPermission()
	try
		tell application "System Events"
			return UI elements enabled
		end tell
	on error
		return false
	end try
end hasAccessibilityPermission

on promptForAccessibilityPermission()
	try
		display dialog ¬
			"To open Terminal in a new tab, iTermPortal needs Accessibility permission." & return & return & ¬
			"Add iTermPortal in System Settings → Privacy & Security → Accessibility, then try again. Until then, Terminal will open in a new window." ¬
			buttons {"Not now", "Open Settings"} default button "Open Settings" with title "iTermPortal"
		if button returned of result is "Open Settings" then
			do shell script "open 'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility'"
		end if
	end try
end promptForAccessibilityPermission

-- >>> Ghostty.applescript
on launchGhostty(targetPath, openMode)
	if openMode is "new_tab" then
		my launchGhosttyNewTab(targetPath)
	else if openMode is "new_window" then
		my launchGhosttyNewWindow(targetPath)
	else
		my launchGhosttyNewTerminal(targetPath)
	end if
end launchGhostty

on launchGhosttyNewTerminal(targetPath)
	try
		do shell script "open -na Ghostty --args --working-directory=" & quoted form of targetPath
	on error
		try
			do shell script "open -na Ghostty " & quoted form of targetPath
		on error
			my launchFallbackTerminal("Ghostty", targetPath, "new_terminal")
		end try
	end try
end launchGhosttyNewTerminal

on launchGhosttyNewWindow(targetPath)
	-- Opening a folder through Launch Services follows Ghostty's configurable Dock
	-- drop behavior, whose default is a new tab. Use Ghostty's explicit macOS
	-- "New Ghostty Window Here" service so this mode always creates a window.
	try
		my launchGhosttyService("new-window", targetPath)
	on error
		-- Older Ghostty builds may not register the service. A separate app
		-- instance is the closest fallback that cannot target an existing tab.
		my launchGhosttyNewTerminal(targetPath)
	end try
end launchGhosttyNewWindow

on launchGhosttyService(serviceMode, targetPath)
	set appPath to POSIX path of (path to me)
	set helperPath to appPath & "Contents/MacOS/iTermPortalGhosttyService"
	set helperCommand to quoted form of helperPath & " " & quoted form of serviceMode & " " & quoted form of targetPath
	do shell script helperCommand
end launchGhosttyService

on launchGhosttyNewTab(targetPath)
	try
		do shell script "open -a Ghostty " & quoted form of targetPath
	on error
		my launchGhosttyNewTerminal(targetPath)
	end try
end launchGhosttyNewTab

-- >>> Warp.applescript
on launchWarp(targetPath, openMode)
	if openMode is "new_tab" then
		my launchWarpNewTab(targetPath)
	else if openMode is "new_window" then
		my launchWarpNewWindow(targetPath)
	else
		my launchWarpNewTerminal(targetPath)
	end if
end launchWarp

on launchWarpNewTerminal(targetPath)
	try
		do shell script "open -na Warp " & quoted form of targetPath
	on error
		my launchWarpNewWindow(targetPath)
	end try
end launchWarpNewTerminal

on launchWarpNewWindow(targetPath)
	try
		set encodedPath to my urlEncodePath(targetPath)
		do shell script "open 'warp://action/new_window?path=" & encodedPath & "'"
	on error
		my launchFallbackTerminal("Warp", targetPath, "new_window")
	end try
end launchWarpNewWindow

on launchWarpNewTab(targetPath)
	try
		set encodedPath to my urlEncodePath(targetPath)
		do shell script "open 'warp://action/new_tab?path=" & encodedPath & "'"
	on error
		my launchWarpNewWindow(targetPath)
	end try
end launchWarpNewTab

on urlEncodePath(targetPath)
	return do shell script "python3 -c 'import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))' " & quoted form of targetPath
end urlEncodePath

-- >>> Rex.applescript
property rexBundleID : "com.superlogical.rex"

on launchRex(targetPath, openMode)
	if openMode is "new_tab" then
		my launchRexNewTab(targetPath)
	else if openMode is "new_window" then
		my launchRexNewWindow(targetPath)
	else
		my launchRexNewTerminal(targetPath)
	end if
end launchRex

on launchRexNewTerminal(targetPath)
	-- Each Rex process is a separate client of the same Rex server, so -n starts
	-- a real second instance. A Rex that launches with a folder opens its window
	-- on a new session there.
	try
		do shell script "open -n -b " & rexBundleID & " " & quoted form of targetPath
	on error
		my launchRexNewWindow(targetPath)
	end try
end launchRexNewTerminal

on launchRexNewTab(targetPath)
	-- Rex opens a folder sent through Launch Services the way it opens one
	-- dropped on its Dock icon: as a new tab in the session of the Rex window
	-- used last.
	try
		do shell script "open -b " & rexBundleID & " " & quoted form of targetPath
	on error
		my launchFallbackTerminal("Rex", targetPath, "new_tab")
	end try
end launchRexNewTab

on launchRexNewWindow(targetPath)
	if not (application id rexBundleID is running) then
		my launchRexNewTab(targetPath)
		return
	end if

	set rexCLI to my rexCommandLineTool()
	if rexCLI is missing value then
		my launchRexNewTab(targetPath)
		return
	end if

	-- Rex's New Window action opens a window on a new session in the home
	-- folder, and takes no folder. Find that session by its ID, then replace its
	-- one tab with a tab in the target folder through Rex's command-line tool.
	-- Folders sent to Rex after the action can land in the previous window.
	try
		set newSession to my openRexWindowOnNewSession()
	on error
		my launchRexNewTab(targetPath)
		return
	end try
	if newSession is missing value then
		my launchRexNewTab(targetPath)
		return
	end if

	try
		my moveRexSessionToFolder(rexCLI, newSession, targetPath)
	on error
		my launchRexNewTab(targetPath)
	end try
end launchRexNewWindow

on rexCommandLineTool()
	try
		set rexAppPath to POSIX path of (path to application id rexBundleID)
		set rexCLI to rexAppPath & "Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
		do shell script "test -x " & quoted form of rexCLI
		return rexCLI
	on error
		return missing value
	end try
end rexCommandLineTool

-- Returns {session ID, host address, remote}, or missing value when no new
-- session appears. Rex's terminology is compiled at run time because build
-- machines don't have Rex installed.
on openRexWindowOnNewSession()
	set tellRex to "tell application id \"" & rexBundleID & "\""
	set scriptSource to tellRex & return & ¬
		"set knownSessionIDs to id of every session" & return & ¬
		"activate" & return & ¬
		"perform \"client.window.new\"" & return & ¬
		"end tell" & return & ¬
		"repeat 30 times" & return & ¬
		tellRex & return & ¬
		"repeat with candidate in (every session)" & return & ¬
		"if knownSessionIDs does not contain (id of candidate) then return {id of candidate, host name of candidate, remote of candidate}" & return & ¬
		"end repeat" & return & ¬
		"end tell" & return & ¬
		"delay 0.1" & return & ¬
		"end repeat" & return & ¬
		"return missing value"
	return run script scriptSource
end openRexWindowOnNewSession

on moveRexSessionToFolder(rexCLI, newSession, targetPath)
	set {appSessionID, hostAddress, isRemote} to newSession
	if isRemote then error "The new Rex session runs on another computer."

	-- AppleScript names a session "<host ID>/session:<UUID>"; the CLI takes the part from "session:".
	set sessionOffset to offset of "session:" in appSessionID
	if sessionOffset is 0 then error "Unexpected Rex session ID: " & appSessionID
	set sessionID to text sessionOffset thru -1 of appSessionID

	set rexCommand to quoted form of rexCLI & " --autostart=false -S " & quoted form of hostAddress
	set sessionOption to " -s " & quoted form of sessionID
	set blankWindowIDs to paragraphs of (do shell script rexCommand & " window ls" & sessionOption & " -q --short=false")
	if (count of blankWindowIDs) is not 1 then error "The new Rex session has more than one tab."

	do shell script rexCommand & " window new" & sessionOption & " -c " & quoted form of targetPath
	try
		do shell script rexCommand & " window close" & sessionOption & " " & quoted form of (item 1 of blankWindowIDs)
	end try
end moveRexSessionToFolder
