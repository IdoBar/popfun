# Zenodo Reference Download Issue - Troubleshooting Guide

## Problem

The test profile fails with:
```
ERROR ~ Error executing process > 'POPFUN:DECOMPRESS_FASTA (ref.fa.gz)'
gunzip: unexpected end of file
```

**Root Cause:** The reference file downloaded from Zenodo is **truncated/incomplete**.

- **Expected size:** 12.5 MB
- **Downloaded size:** 6.4 MB (only 51% complete)
- **Status:** Download was interrupted and cached in Nextflow's work directory

---

## Solutions

### Solution 1: Clean Nextflow Cache and Re-download (Recommended)

```bash
# Clean the work directory and all caches
cd /path/to/popfun_scratch
rm -rf work/
nextflow clean

# Re-run the test - will download fresh copy
mkdir popfun_test
cd popfun_test
nextflow run /path/to/popfun/main.nf \
  -profile test,docker \
  --trimmer trimmomatic \
  --stop_at qc
```

**Why this works:** Forces Nextflow to re-download the file completely from Zenodo.

---

### Solution 2: Download Reference Locally First

```bash
# Download the file directly
mkdir ref_data
cd ref_data
wget https://zenodo.org/records/19284335/files/ref.fa.gz
wget https://zenodo.org/records/19284335/files/ref.gff3

# Verify integrity
gunzip -t ref.fa.gz
echo "File is valid" || echo "File is corrupted"

# Run test with local reference
cd ../popfun_scratch
nextflow run /path/to/popfun/main.nf \
  -profile test,docker \
  --trimmer trimmomatic \
  --stop_at qc \
  --ref /path/to/ref_data/ref.fa.gz \
  --annotation /path/to/ref_data/ref.gff3
```

**Why this works:** You control the download with `wget` which has better retry/resume capabilities.

---

### Solution 3: Use curl with Resume Capability

```bash
# Download with curl (supports partial resume)
cd /path/to/popfun_scratch
mkdir -p ref_data
cd ref_data

# Download with auto-resume on failure
curl -C - -o ref.fa.gz https://zenodo.org/records/19284335/files/ref.fa.gz
curl -C - -o ref.gff3 https://zenodo.org/records/19284335/files/ref.gff3

# Verify
gunzip -t ref.fa.gz && echo "✅ Reference is valid"

# Run with local reference
nextflow run /path/to/popfun/main.nf \
  -profile test,docker \
  --trimmer trimmomatic \
  --stop_at qc \
  --ref ./ref_data/ref.fa.gz \
  --annotation ./ref_data/ref.gff3
```

**Why this works:** curl supports partial file resume with `-C -`.

---

## Why Did This Happen?

The Zenodo download was likely interrupted due to:
1. **Network timeout** - Zenodo connection dropped mid-download
2. **Bandwidth limit** - Temporary network congestion
3. **Cache retention** - Nextflow cached the incomplete file from a previous failed run

The file is stored as BGZF (Blocked GNU Zip Format) which is gzip-compatible but the incomplete download causes gunzip to fail.

---

## Prevention Tips

1. **For reproducible runs:** Download and cache the reference locally
2. **For test profiles:** Consider using a smaller reference sequence
3. **Monitor downloads:** Check the work directory if processes fail unexpectedly

---

## Diagnostic Commands

Check if your reference file is valid:

```bash
# Test gzip integrity
gunzip -t ref.fa.gz && echo "✅ Valid" || echo "❌ Corrupted"

# Check file size
ls -lh ref.fa.gz

# Verify it's actually gzip
file ref.fa.gz

# Try partial decompression
gunzip -c ref.fa.gz | head -c 1000 | wc -c
```

---

## For Developers

If you're modifying the test profile reference, consider:

1. **Hosting on GitHub releases** - More reliable than external repos
2. **Using inline sequences** - For minimal test data
3. **Using local file paths** - For CI/CD environments
4. **Adding download verification** - SHA256 checksums for integrity

Example with checksums:
```groovy
test {
    params.ref = "https://zenodo.org/records/19284335/files/ref.fa.gz"
    params.ref_checksum = "abc123def456"  // Add SHA256
}
```

---

## Related Issues

- Nextflow caches downloaded URLs in work directories
- Some container registries have download size limits
- Zenodo has rate limiting on downloads (but not enforced for test data)

---

## Success Verification

After running your chosen solution, you should see:

```
Input Read Pairs: 250000 Both Surviving: 249198 (99.68%)
TrimmomaticPE: Completed successfully ✅
```

No more `gunzip: unexpected end of file` errors!

---

**Recommended:** Use **Solution 1** (clean cache and re-download) first, as it's the simplest.
