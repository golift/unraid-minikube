.PHONY: build test check

build:
	./build.sh

test:
	./test/run.sh

check:
	shellcheck -x build.sh hack/bump-versions.sh src/*.sh test/*.sh
	./test/run.sh
