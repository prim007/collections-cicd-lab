Collections API - CodeDeploy Direct Python Startup Fix (v2)

This package contains:
  scripts/start.ps1
  scripts/stop.ps1

Change from v1:
The ScheduledTasks module on the target Windows Server rejects the optional
battery-related parameters DisallowStartIfOnBatteries and StopIfGoingOnBatteries.
Those options have been removed. They are not needed for this EC2 demonstration.

Apply from the Mac project folder by extracting this ZIP into the repository root.
Then inspect the diff, commit and push. Do not retry deployment until the push succeeds.

The startup design itself is otherwise unchanged: Task Scheduler starts the
virtual-environment python.exe directly, and start.ps1 waits for /health.
