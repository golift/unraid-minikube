.PHONY: build test

build:
	./build.sh

test: build
	./test/run.sh
