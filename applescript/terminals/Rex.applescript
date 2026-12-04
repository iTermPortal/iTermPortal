property rexBundleID : "com.superlogical.rex"

on launchRex(targetPath, openMode)
	if openMode is "new_tab" then
		my launchRexNewTab(targetPath)
	else if openMode is "new_window" then
		my launchRexNewWindow(targetPath)
	else if openMode is "new_session" then
		my launchRexNewSession(targetPath)
	else if openMode is "split_right" then
		my launchRexPane(targetPath, "right")
	else if openMode is "split_down" then
		my launchRexPane(targetPath, "below")
	else if openMode is "floating_pane" then
		my launchRexPane(targetPath, "floating")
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

on launchRexNewSession(targetPath)
	if not (application id rexBundleID is running) then
		my launchRexNewTab(targetPath)
		return
	end if

	-- Rex shows the new session in the window used last. Activating Rex first
	-- could make another of its windows that window.
	set scriptSource to "on run {targetPath}" & return & ¬
		my tellRexSource() & return & ¬
		"show (new session at targetPath)" & return & ¬
		"end tell" & return & ¬
		"end run"
	try
		run script scriptSource with parameters {targetPath}
	on error
		my launchRexNewTab(targetPath)
	end try
end launchRexNewSession

-- placement is a rex split direction (right, below), or floating.
on launchRexPane(targetPath, placement)
	if not (application id rexBundleID is running) then
		my launchRexNewTab(targetPath)
		return
	end if

	set rexCLI to my rexCommandLineTool()
	if rexCLI is missing value then
		my launchRexNewTab(targetPath)
		return
	end if

	-- The pane goes into the active tab of the session the Rex window used last
	-- shows, beside its focused pane.
	try
		set shownSession to my rexShownSession()
		if shownSession is missing value then error "No Rex window shows a session."
		set {rexCommand, sessionOption} to my rexSessionTarget(rexCLI, shownSession)
		if placement is "floating" then
			set layerArgs to "{\"bounds\":[0.1,0.1,0.8,0.8],\"focus\":true,\"layout\":{\"block\":{\"flavor\":\"com.superlogical.terminal.shell\",\"options\":{\"cwd\":" & my jsonString(targetPath) & "}}}}"
			do shell script rexCommand & " api call" & sessionOption & " session.new_layer " & quoted form of layerArgs
		else
			do shell script rexCommand & " split" & sessionOption & " --split=" & placement & " -c " & quoted form of targetPath
		end if
		try
			my showRexSession(item 1 of shownSession)
		end try
	on error
		my launchRexNewTab(targetPath)
	end try
end launchRexPane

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

-- Rex's terminology is compiled at run time because build machines don't have
-- Rex installed. A variable app reference can't load the dictionary, so the
-- source names the app literally.
on tellRexSource()
	return "tell application id \"" & rexBundleID & "\""
end tellRexSource

-- Returns {session ID, host address, remote}, or missing value when no new
-- session appears.
on openRexWindowOnNewSession()
	set scriptSource to my tellRexSource() & return & ¬
		"set knownSessionIDs to id of every session" & return & ¬
		"activate" & return & ¬
		"perform \"client.window.new\"" & return & ¬
		"end tell" & return & ¬
		"repeat 30 times" & return & ¬
		my tellRexSource() & return & ¬
		"repeat with candidate in (every session)" & return & ¬
		"if knownSessionIDs does not contain (id of candidate) then return {id of candidate, host name of candidate, remote of candidate}" & return & ¬
		"end repeat" & return & ¬
		"end tell" & return & ¬
		"delay 0.1" & return & ¬
		"end repeat" & return & ¬
		"return missing value"
	return run script scriptSource
end openRexWindowOnNewSession

-- Returns {session ID, host address, remote} for the session the Rex window
-- used last shows, or missing value when it shows none. Activating Rex before
-- this could make another of its windows the one used last.
on rexShownSession()
	set scriptSource to my tellRexSource() & return & ¬
		"set shownSession to current session" & return & ¬
		"if shownSession is missing value then return missing value" & return & ¬
		"return {id of shownSession, host name of shownSession, remote of shownSession}" & return & ¬
		"end tell"
	return run script scriptSource
end rexShownSession

-- Brings Rex to the front showing the session, in the window used last.
on showRexSession(appSessionID)
	set scriptSource to "on run {appSessionID}" & return & ¬
		my tellRexSource() & return & ¬
		"show session id appSessionID" & return & ¬
		"end tell" & return & ¬
		"end run"
	run script scriptSource with parameters {appSessionID}
end showRexSession

-- Returns {CLI command for the session's server, CLI session option}.
on rexSessionTarget(rexCLI, sessionInfo)
	set {appSessionID, hostAddress, isRemote} to sessionInfo
	if isRemote then error "The Rex session runs on another computer."

	-- AppleScript names a session "<host ID>/session:<UUID>"; the CLI takes the part from "session:".
	set sessionOffset to offset of "session:" in appSessionID
	if sessionOffset is 0 then error "Unexpected Rex session ID: " & appSessionID
	set sessionID to text sessionOffset thru -1 of appSessionID

	set rexCommand to quoted form of rexCLI & " --autostart=false -S " & quoted form of hostAddress
	return {rexCommand, " -s " & quoted form of sessionID}
end rexSessionTarget

on moveRexSessionToFolder(rexCLI, newSession, targetPath)
	set {rexCommand, sessionOption} to my rexSessionTarget(rexCLI, newSession)
	set blankWindowIDs to paragraphs of (do shell script rexCommand & " window ls" & sessionOption & " -q --short=false")
	if (count of blankWindowIDs) is not 1 then error "The new Rex session has more than one tab."

	do shell script rexCommand & " window new" & sessionOption & " -c " & quoted form of targetPath
	try
		do shell script rexCommand & " window close" & sessionOption & " " & quoted form of (item 1 of blankWindowIDs)
	end try
end moveRexSessionToFolder

on jsonString(rawText)
	set escapedText to rawText
	repeat with replacement in {{"\\", "\\\\"}, {"\"", "\\\""}, {tab, "\\t"}, {linefeed, "\\n"}, {return, "\\r"}}
		set AppleScript's text item delimiters to item 1 of replacement
		set textParts to text items of escapedText
		set AppleScript's text item delimiters to item 2 of replacement
		set escapedText to textParts as text
	end repeat
	set AppleScript's text item delimiters to ""
	return "\"" & escapedText & "\""
end jsonString
