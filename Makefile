.PHONY: build test check

build:
	./build.sh

test: build
	./test/run.sh

check: build
	shellcheck -x build.sh hack/bump-versions.sh src/*.sh test/*.sh
	./test/run.sh
