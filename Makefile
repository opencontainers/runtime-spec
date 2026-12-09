
# base revision for validating commits locally; in GitHub Actions git-validation
# determines the commit range from the triggering event (e.g. only the PR commits)
GIT_VALIDATION_BASE ?= origin/main
GIT_VALIDATION_VERSION ?= v1.3.0
OUTPUT_DIRNAME    ?= output
DOC_FILENAME      ?= oci-runtime-spec
DOCKER            ?= $(shell command -v docker 2>/dev/null)
PANDOC            ?= $(shell command -v pandoc 2>/dev/null)
PANDOC_IMAGE      ?= ghcr.io/opencontainers/pandoc:2.9.2.1-9.fc34.x86_64@sha256:590c5c7aaa6e8e7a4debae7e9102c837daa0c8a76f8f5b5c9831ea5f755e3e95
ifeq "$(strip $(PANDOC))" ''
	ifneq "$(strip $(DOCKER))" ''
		PANDOC = $(DOCKER) run \
			--security-opt label=disable \
			--rm \
			-v $(shell pwd)/:/input/:ro \
			-v $(shell pwd)/$(OUTPUT_DIRNAME)/:/$(OUTPUT_DIRNAME)/ \
			-u $(shell id -u) \
			$(PANDOC_IMAGE)
		PANDOC_SRC := /input/
		PANDOC_DST := /
	endif
endif

# These docs are in an order that determines how they show up in the PDF/HTML docs.
DOC_FILES := \
	version.md \
	spec.md \
	principles.md \
	bundle.md \
	runtime.md \
	runtime-linux.md \
	config.md \
	config-linux.md \
	config-solaris.md \
	features.md \
	features-linux.md \
	glossary.md

default: docs

docs: $(OUTPUT_DIRNAME)/$(DOC_FILENAME).pdf $(OUTPUT_DIRNAME)/$(DOC_FILENAME).html

ifeq "$(strip $(PANDOC))" ''
$(OUTPUT_DIRNAME)/$(DOC_FILENAME).pdf $(OUTPUT_DIRNAME)/$(DOC_FILENAME).html:
	$(error cannot build $@ without either pandoc or docker)
else
$(OUTPUT_DIRNAME)/$(DOC_FILENAME).pdf: $(DOC_FILES)
	mkdir -p $(OUTPUT_DIRNAME)/ && \
	$(PANDOC) -f markdown_github -t latex -o $(PANDOC_DST)$@ $(patsubst %,$(PANDOC_SRC)%,$(DOC_FILES))

$(OUTPUT_DIRNAME)/$(DOC_FILENAME).html: $(DOC_FILES)
	mkdir -p $(OUTPUT_DIRNAME)/ && \
	$(PANDOC) -f markdown_github -t html5 -o $(PANDOC_DST)$@ $(patsubst %,$(PANDOC_SRC)%,$(DOC_FILES))
endif

version.md: ./specs-go/version.go
	go run ./.tool/version-doc.go > $@

.PHONY: test
test:
	go test ./...

.PHONY: lint
lint:
	golangci-lint run
	cd schema/validate && golangci-lint run --path-prefix schema/validate

# In GitHub Actions, git-validation (>= v1.3.0) checks only the commits of the
# triggering event (the pull request, merge group, or push). This requires the
# full git history (actions/checkout with fetch-depth: 0).
# Locally, it checks the commits on this branch that are not in $(GIT_VALIDATION_BASE).
.gitvalidation:
	@which git-validation > /dev/null 2>/dev/null || (echo "ERROR: git-validation not found. Consider 'make install.tools' target" && false)
ifeq "$(GITHUB_ACTIONS)" "true"
	git-validation -v -run DCO,short-subject,dangling-whitespace
else
	git-validation -v -run DCO,short-subject,dangling-whitespace -range $(GIT_VALIDATION_BASE)..HEAD
endif

install.tools: .install.gitvalidation

.install.gitvalidation:
	go install github.com/vbatts/git-validation@$(GIT_VALIDATION_VERSION)

clean:
	rm -rf $(OUTPUT_DIRNAME) *~
	rm -f version.md

