# Release recovery standard

Before each sprint record known-good Godot source, website commit, packaged manifest and deployment. Preserve recovery refs in both repositories. Prefer forward correction for bounded defects; rollback for severe startup, navigation, security or data-integrity failures. Do not reset shared main or discard user data. Check schema compatibility and preserve backups before any rollback. Restore matching website runtime and source through reviewed revert/promotion PRs, verify manifest hashes, deploy, and repeat physical acceptance. A Render rollback alone is temporary until repository state is reconciled.

RA-02B recovery: both repositories recovery/ra02b-accepted. Godot 85de984bb99b1a7df2121c94cbecf2693cacc604; website 7dfdd492cff54809bdec38361f2ce273d814d7cb; build pocketpt-ra02b-isolation-85de984; PCK SHA256 7cbd699592148d35499e6a3b8ca7c1effe355e3f52d9e0456fd538003f97741c. Owner accepted single-device transitions; multiplayer retest pending.

Pre-stadium recovery: both repositories recovery/pre-stadium. Godot fa5671f2bf58abcfe601689dd560f0ade33c7acd; website afd6ca3c22cb33043fb19fc0c90af6276dae2783. Recovery procedure not yet rehearsed.
