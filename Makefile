# Delta Force: Black Hawk Down and Team Sabre, built from source.
#
#   make          build every binary that has source into src/built/Release/
#   make retail   install the retail game from your two disc images (once),
#                 and check it
#   make progress how much of the build is byte-identical to the retail game
#   make help     everything else
#
# Needs only docker on the host, the submodules (`git submodule update
# --init`): ext/toolchains/, the compilers (ext/toolchains/README.md);
# ext/tools/, the reconstruction tools -- and your own images of the two
# discs, in isos/ (or DFSRC_ISOS=<dir>), from which `make retail` installs
# the retail game (build/discs.py). Every step runs in a throwaway container
# of the image docker/Dockerfile describes, with this checkout mounted at
# /repo, as you.

IMAGE     ?= dfsrc-build
# One name for each run: two runs at once (agents in parallel) must not collide.
CONTAINER ?= dfsrc-build-$(shell date +%s%N)

# Your disc images, if they are not in isos/: DFSRC_ISOS=<directory>
# (mounted read-only). DFSRC_IMAGE_CHECK=0 accepts images that are not in
# isos/SHA256SUMS (every installed file is still checked).
DFSRC_ISOS ?=
ISO_MOUNT := $(if $(DFSRC_ISOS),-v $(abspath $(DFSRC_ISOS)):/isos:ro -e DFSRC_ISOS=/isos)

DOCKER_RUN = docker run --rm --init --name $(CONTAINER) \
	-u $(shell id -u):$(shell id -g) -e HOME=/tmp/home $(if $(JOBS),-e DFSRC_JOBS=$(JOBS)) \
	$(if $(DFSRC_IMAGE_CHECK),-e DFSRC_IMAGE_CHECK=$(DFSRC_IMAGE_CHECK)) \
	$(if $(DFSRC_SKIP_RETAIL_CHECK),-e DFSRC_SKIP_RETAIL_CHECK=$(DFSRC_SKIP_RETAIL_CHECK)) \
	$(if $(filter 1,$(NODISCS)),-e DFSRC_NODISCS=1) $(if $(filter 1,$(PACKAGE)),-e DFSRC_PACKAGE=1) \
	-v $(CURDIR):/repo -w /repo $(ISO_MOUNT) $(IMAGE)

.PHONY: link all game modern debug modern-debug game-dir mixtest check-toolchain image retail retail-list reference progress progress-update progress-ci \
	check-tools shell clean distclean help

# NODISCS=1: build without the retail game (as CI does). The binaries are
# the same; the game directory of a variant, out/dfbhd-<variant>-nodiscs/,
# has no game data, and its public archive is written (build/variant.sh,
# build/package.sh). PACKAGE=1: write the public archive of a variant built
# with the retail game too.
NODISCS ?=
PACKAGE ?=
RETAIL_DEP := $(if $(filter 1,$(NODISCS)),,retail)

# Parallel compile jobs inside the build (build/build.mk); empty: one per CPU
JOBS ?=

all: game

help:
	@echo "make            build every binary that has source (build/compile.sh) into"
	@echo "                src/built/Release/; make progress scores them"
	@echo "make retail     install the retail game, Black Hawk Down with Team Sabre over it,"
	@echo "                from your two disc images in isos/ into out/retail/dfbhd-ts-usa/"
	@echo "                (once; game/ is the game, cd/ the movies it plays from the disc),"
	@echo "                and check it against build/retail-files.txt"
	@echo "make retail-list  write build/retail-files.txt again from the disc images"
	@echo "                (build/discs.py scan; only when what the install takes changes)"
	@echo "make reference  copy the retail binaries and their function tables into out/reference/"
	@echo "make progress   score the build against the retail binaries; fails if a"
	@echo "                function recorded in progress/identical.txt stops matching"
	@echo "make progress-update  record the score in progress/ and its README.md"
	@echo "make progress-ci  the check without the retail game: the build against"
	@echo "                progress/hashes/ (finds no new matches)"
	@echo "make link       link our dfbhd.exe and dfbhdmed.exe (stubs for what is not written)"
	@echo "make run        run it under Wine on a virtual display (EXE=retail: retail's)"
	@echo "make modern     the modern build (/D DFSRC_MODERN) and its game directory"
	@echo "                out/dfbhd-modern/ (./linux-run.sh plays it); also debug,"
	@echo "                modern-debug, and game-dir (the release build)"
	@echo "make NODISCS=1 modern   (or debug, modern-debug, game-dir) the build"
	@echo "                without the retail game, as CI does, and its public archive"
	@echo "                out/dfbhd-<legacy|modern>-<release|debug>-public.tar.gz, with"
	@echo "                the install scripts (build/package.sh, docs/INSTALL.md);"
	@echo "                PACKAGE=1: the public archive of a build with the retail game"
	@echo "make mixtest    the C mixer of the modern build against the assembly mixer"
	@echo "make shell      a shell in the build container"
	@echo "make image      (re)build the docker image $(IMAGE)"
	@echo "make clean      remove out/ (and with it the installed retail game) and every build output"
	@echo "make distclean  clean, and remove the docker image too"
	@echo
	@echo "Variables: DFSRC_ISOS=<dir> (your disc images, if not in isos/)"
	@echo "           DFSRC_IMAGE_CHECK=0 (accept images not in isos/SHA256SUMS)"
	@echo "           IMAGE_BUILD=0 (use the docker image as it is, as CI does)"

TOOLCHAIN_FILES = ext/toolchains/msvc-6.00-8966/BIN/cl.exe ext/toolchains/msvc-6.00-8168/BIN/cl.exe \
	ext/toolchains/msvc-6.00-9782/Common/MSDev98/Bin/RC.EXE ext/toolchains/msvc-7.10-3077/bin/cl.exe \
	ext/toolchains/msvc-7.00-9466/bin/cl.exe \
	ext/toolchains/dxsdk-8.1/include/d3d8.h

game: check-toolchain check-tools image
	$(DOCKER_RUN) bash build/compile.sh

check-toolchain:
	@for f in $(TOOLCHAIN_FILES); do [ -f $$f ] || { echo "error: $$f not found -- the compilers are the ext/toolchains/ submodule: run git submodule update --init (ext/toolchains/README.md)" >&2; exit 1; }; done

# IMAGE_BUILD=0: use $(IMAGE) as it is.
IMAGE_BUILD ?= 1
image:
ifeq ($(IMAGE_BUILD),0)
	@docker image inspect $(IMAGE) >/dev/null 2>&1 || \
	  { echo "error: IMAGE_BUILD=0, but there is no docker image $(IMAGE)" >&2; exit 1; }
else
	@docker build -q -t $(IMAGE) docker/ >/dev/null || \
	  { echo "error: could not build the docker image (docker/Dockerfile)" >&2; exit 1; }
endif
	@echo "== docker image $(IMAGE) ready"

# The retail game the build takes its data from (build/retail.sh): installed
# from your disc images (isos/, or DFSRC_ISOS) by build/discs.py the first
# time, checked against build/retail-files.txt every time.
retail: image
	@$(DOCKER_RUN) bash -c 'source build/retail.sh && retail_install && retail_verify'

retail-list: image
	$(DOCKER_RUN) python3 build/discs.py scan

reference: check-tools retail
	$(DOCKER_RUN) bash build/reference.sh

# The scoreboard (build/progress.sh, progress/README.md). COMPLETE=1,
# COVERED=1: the stricter checks; ACCEPT_LOSSES=1: record a run that lost
# functions.
# the game as an executable: the objects of dfbhd, stubs for what is not
# written, import libraries for the third-party DLLs (build/link.sh);
# output in src/built/Release/dfbhd-link/; then dfbhdlc.exe, the game
# without the in-game browser, in src/built/Release/dfbhdlc-link/. The
# mission editor the same way (build/medlink.sh), into
# src/built/Release/dfbhdmed-link/
link: game
	$(DOCKER_RUN) bash -c 'bash build/link.sh dfbhd && bash build/link.sh dfbhdlc && bash build/medlink.sh && bash build/oedlink.sh'

# a variant and its game directory out/dfbhd-<variant>/ (build/variant.sh):
# modern (/D DFSRC_MODERN), debug, modern-debug; game-dir: the release build
modern debug modern-debug: check-toolchain check-tools image $(RETAIL_DEP)
	$(DOCKER_RUN) bash build/variant.sh $@
game-dir: check-toolchain check-tools image $(RETAIL_DEP)
	$(DOCKER_RUN) bash build/variant.sh release
# the C mixer of the modern build against the assembly mixer (build/mixtest.sh)
mixtest: game retail
	$(DOCKER_RUN) bash build/mixtest.sh

# run the game under Wine on a virtual display (build/run.sh): EXE=retail
# runs retail's dfbhd.exe, to check the environment; SECS how long
run: link
	$(DOCKER_RUN) bash build/run.sh $(or $(EXE),ours) $(or $(SECS),60)

progress: check-tools retail link
	$(DOCKER_RUN) bash -c '$(if $(COMPLETE),COMPLETE=1) $(if $(COVERED),COVERED=1) bash build/progress.sh check'

progress-update: check-tools retail link
	$(DOCKER_RUN) bash -c '$(if $(ACCEPT_LOSSES),ACCEPT_LOSSES=1) bash build/progress.sh update'

progress-ci: check-tools image
	$(DOCKER_RUN) bash build/progress.sh ci

check-tools:
	@[ -f ext/tools/progress.py ] || { echo "error: ext/tools/ is empty -- run git submodule update --init" >&2; exit 1; }

shell: image
	docker run --rm -it --init -u $(shell id -u):$(shell id -g) -e HOME=/tmp/home \
	  -v $(CURDIR):/repo -w /repo $(ISO_MOUNT) $(IMAGE) bash

clean:
	rm -rf out/ .build/ .wine/ src/built/

distclean: clean
	-docker rmi $(IMAGE)
