.PHONY: check test demo
check: test demo

test:
	python3 -m unittest discover -s app -v

demo:
	python3 scripts/demo.py
