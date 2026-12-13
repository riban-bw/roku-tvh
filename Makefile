# Build and sideload the channel.
#   make            -> out/tvh-recordings.zip
#   make install ROKU_PASS=devpassword          (ROKU_IP defaults to 192.168.1.151;
#                                               installed as squashfs)
#   make package VERSION=1.2.3 ROKU_PASS=devpassword
#                                            -> out/tvh-recordings-1.2.3.pkg, signed
#                                               for the public channel
#   make rekey PKG=old.pkg ROKU_PASS=devpassword
#                                            -> puts the signing key of an earlier
#                                               package back on the Roku
APP     := tvh-recordings
ZIP     := out/$(APP).zip
SOURCES := manifest $(shell find source components images config -type f)
ROKU_USER ?= rokudev
ROKU_IP   ?= 192.168.1.151
# Signing key (from `genkey`): kept in .dev_details (not in git) as
# "Password: ..." and "DevID: ...", or given as ROKU_SIGN_PASS / ROKU_DEVID.
ROKU_SIGN_PASS ?= $(shell sed -n 's/^Password: *//p' .dev_details 2>/dev/null)
ROKU_DEVID     ?= $(shell sed -n 's/^DevID: *//p' .dev_details 2>/dev/null)

# Version: major.minor from the most recent git tag (e.g. v0.1), build
# number counted up on every build (kept in .build_number, restarting at
# 1 for a new tag). The packaged manifest carries it; the manifest in the
# tree is left as it is. VERSION=major.minor.build sets the version
# exactly instead (as `make package` does) and leaves .build_number alone.
$(ZIP): $(SOURCES)
	@mkdir -p out/stage
	@rm -f $@
	zip -q -r $@ manifest source components images config
	@if [ -n "$(VERSION)" ]; then \
		major=$$(echo "$(VERSION)" | cut -d. -f1); minor=$$(echo "$(VERSION)" | cut -d. -f2); \
		build=$$(echo "$(VERSION)" | cut -d. -f3); \
	else \
		tag=$$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^[^0-9]*//'); \
		major=$$(echo "$$tag" | cut -d. -f1); minor=$$(echo "$$tag" | cut -s -d. -f2); \
		[ -n "$$major" ] || major=0; [ -n "$$minor" ] || minor=0; \
		last=$$(cat .build_number 2>/dev/null); \
		if [ "$${last% *}" = "$$major.$$minor" ]; then build=$$(( $${last#* } + 1 )); else build=1; fi; \
		echo "$$major.$$minor $$build" > .build_number; \
	fi; \
	sed -e "s/^major_version=.*/major_version=$$major/" \
	    -e "s/^minor_version=.*/minor_version=$$minor/" \
	    -e "s/^build_version=.*/build_version=$$build/" manifest > out/stage/manifest; \
	(cd out/stage && zip -q ../$(APP).zip manifest); \
	echo "Built $@ (version $$major.$$minor.$$build)"

install: $(ZIP)
	@test -n "$(ROKU_IP)" || (echo "Set ROKU_IP=<address of your Roku>"; exit 1)
	@test -n "$(ROKU_PASS)" || (echo "Set ROKU_PASS=<developer mode password>"; exit 1)
	@# The Roku can drop the connection on the first (unauthenticated) digest
	@# round while the zip is uploading, which shows up as a 401: retry.
	@for try in 1 2 3; do \
		code=$$(curl -sS -o out/install.html -w '%{http_code}' --user "$(ROKU_USER):$(ROKU_PASS)" --digest \
			-F "mysubmit=Install with squashfs" -F "archive=@$(ZIP)" \
			"http://$(ROKU_IP)/plugin_install" 2>/dev/null); \
		[ "$$code" = "200" ] && break; \
		sleep 1; \
	 done; \
	if [ "$$code" = "401" ]; then \
		echo "Roku rejected the login (HTTP 401): ROKU_PASS must be the password you set when enabling developer mode."; exit 1; \
	elif [ "$$code" != "200" ]; then \
		echo "Install failed: HTTP $$code from http://$(ROKU_IP)/plugin_install"; exit 1; \
	fi; \
	grep -o '"text":"[^"]*"' out/install.html | sed 's/"text":"//; s/"$$//' | head -3; \
	if grep -q 'Install Failure\|Failed' out/install.html; then exit 1; fi

# Signed package for the public channel, made by the Roku's packager from
# the installed app, so the Roku must hold the signing key (`genkey` once,
# or `make rekey`). The version is set exactly in the packaged manifest and
# in the manifest in the tree, ready to commit and tag as vVERSION.
package:
	@echo "$(VERSION)" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$$' || \
		(echo "Set VERSION=major.minor.build, e.g. make package VERSION=1.0.0"; exit 1)
	@test -n "$(ROKU_SIGN_PASS)" || (echo "No signing password: put 'Password: ...' in .dev_details or set ROKU_SIGN_PASS"; exit 1)
	@test -n "$(ROKU_PASS)" || (echo "Set ROKU_PASS=<developer mode password>"; exit 1)
	@if [ -n "$(ROKU_DEVID)" ]; then \
		mkdir -p out; \
		code=$$(curl -sS -o out/package.html -w '%{http_code}' --digest --user "$(ROKU_USER):$(ROKU_PASS)" "http://$(ROKU_IP)/plugin_package"); \
		if [ "$$code" = "401" ]; then \
			echo "Roku rejected the login (HTTP 401): ROKU_PASS must be the developer mode password, not the signing key password."; exit 1; \
		elif [ "$$code" != "200" ]; then \
			echo "Could not reach the packager: HTTP $$code from http://$(ROKU_IP)/plugin_package"; exit 1; \
		fi; \
		grep -q "$(ROKU_DEVID)" out/package.html || \
		{ echo "The Roku at $(ROKU_IP) does not hold the signing key for Dev ID $(ROKU_DEVID): run make rekey PKG=<an earlier package>, or genkey if there is none"; exit 1; }; \
	fi
	@major=$$(echo "$(VERSION)" | cut -d. -f1); minor=$$(echo "$(VERSION)" | cut -d. -f2); \
	build=$$(echo "$(VERSION)" | cut -d. -f3); \
	sed -i -e "s/^major_version=.*/major_version=$$major/" \
	       -e "s/^minor_version=.*/minor_version=$$minor/" \
	       -e "s/^build_version=.*/build_version=$$build/" manifest
	@rm -f $(ZIP)
	@$(MAKE) --no-print-directory install VERSION=$(VERSION)
	@curl -sS -o out/package.html --digest --user "$(ROKU_USER):$(ROKU_PASS)" \
		-F "mysubmit=Package" --form-string "app_name=$(APP)/$(VERSION)" \
		--form-string "passwd=$(ROKU_SIGN_PASS)" -F "pkg_time=$$(date +%s)000" \
		"http://$(ROKU_IP)/plugin_package"; \
	pkg=$$(grep -o 'P[A-Za-z0-9_]*\.pkg' out/package.html | head -1); \
	if [ -z "$$pkg" ]; then \
		echo "Packaging failed:"; grep -o '"text":"[^"]*"' out/package.html | sed 's/"text":"//; s/"$$//' | head -3; exit 1; \
	fi; \
	curl -sS -f -o out/$(APP)-$(VERSION).pkg --digest --user "$(ROKU_USER):$(ROKU_PASS)" "http://$(ROKU_IP)/pkgs/$$pkg" && \
	echo "Signed package: out/$(APP)-$(VERSION).pkg (version $(VERSION))"; \
	echo "Next: git commit -m 'Version $(VERSION)' manifest && git tag v$(VERSION), then upload the package in the Roku developer dashboard."

# Put the signing key of an earlier package (same Dev ID) back on the Roku,
# e.g. after a factory reset or on another Roku.
rekey:
	@test -n "$(PKG)" || (echo "Set PKG=<an earlier signed package>"; exit 1)
	@test -n "$(ROKU_SIGN_PASS)" || (echo "No signing password: put 'Password: ...' in .dev_details or set ROKU_SIGN_PASS"; exit 1)
	@test -n "$(ROKU_PASS)" || (echo "Set ROKU_PASS=<developer mode password>"; exit 1)
	@curl -sS -o out/rekey.html --digest --user "$(ROKU_USER):$(ROKU_PASS)" \
		-F "mysubmit=Rekey" --form-string "passwd=$(ROKU_SIGN_PASS)" -F "archive=@$(PKG)" \
		"http://$(ROKU_IP)/plugin_inspect"; \
	grep -o '"text":"[^"]*"' out/rekey.html | sed 's/"text":"//; s/"$$//' | head -3

images:
	python3 tools/make_images.py

clean:
	rm -rf out

.PHONY: install package rekey images clean
