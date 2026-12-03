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
