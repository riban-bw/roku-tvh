# Build and sideload the channel.
#   make            -> out/tvh-recordings.zip
#   make install ROKU_PASS=devpassword          (ROKU_IP defaults to 192.168.1.150)
APP     := tvh-recordings
ZIP     := out/$(APP).zip
SOURCES := manifest $(shell find source components images -type f)
ROKU_USER ?= rokudev
ROKU_IP   ?= 192.168.1.150

$(ZIP): $(SOURCES)
	@mkdir -p out
	@rm -f $@
	zip -q -r $@ manifest source components images
	@echo "Built $@"

install: $(ZIP)
	@test -n "$(ROKU_IP)" || (echo "Set ROKU_IP=<address of your Roku>"; exit 1)
	@test -n "$(ROKU_PASS)" || (echo "Set ROKU_PASS=<developer mode password>"; exit 1)
	@# The Roku can drop the connection on the first (unauthenticated) digest
	@# round while the zip is uploading, which shows up as a 401: retry.
	@for try in 1 2 3; do \
		code=$$(curl -sS -o out/install.html -w '%{http_code}' --user "$(ROKU_USER):$(ROKU_PASS)" --digest \
			-F "mysubmit=Install" -F "archive=@$(ZIP)" \
			"http://$(ROKU_IP)/plugin_install" 2>/dev/null); \
		[ "$$code" = "200" ] && break; \
		sleep 1; \
	 done; \
	if [ "$$code" = "401" ]; then \
		echo "Roku rejected the login (HTTP 401): ROKU_PASS must be the password you set when enabling developer mode."; exit 1; \
	elif [ "$$code" != "200" ]; then \
		echo "Install failed: HTTP $$code from http://$(ROKU_IP)/plugin_install"; exit 1; \
	fi; \
	grep -o 'Install Success\|Identical to previous version\|Install Failure[^<]*\|Failure[^<"]*' out/install.html | head -1

images:
	python3 tools/make_images.py

clean:
	rm -rf out

.PHONY: install images clean
