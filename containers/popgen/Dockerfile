# ============================================================
# PopFun POPGEN container
# Includes Python runtime + IQ-TREE 3 + MrBayes
# ============================================================

FROM quay.io/biocontainers/iqtree:3.1.3--h8471819_0 AS iqtree

FROM python:3.9-slim

ENV PIP_NO_CACHE_DIR=1 \
    PYTHONUNBUFFERED=1

LABEL org.opencontainers.image.source="https://github.com/IdoBar/popfun" \
    org.opencontainers.image.title="popfun-popgen" \
    org.opencontainers.image.description="PopFun POPGEN_ANALYSES runtime with IQ-TREE and MrBayes" \
    org.opencontainers.image.licenses="MIT"

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        iqtree \
        mrbayes \
        procps \
    && rm -rf /var/lib/apt/lists/*

COPY --from=iqtree /usr/local/bin/iqtree3 /usr/local/bin/iqtree3

RUN pip install --no-cache-dir \
        numpy==1.23.5 \
        pysam==0.19.1

# Sanity checks
RUN python --version \
    && python -c "import numpy, pysam; print('python-stack-ok')" \
    && command -v iqtree3 \
    && iqtree3 --version \
    && command -v mb \
    && command -v ps
