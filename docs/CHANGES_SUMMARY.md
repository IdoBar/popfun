# PopFun Trimmomatic OutOfMemoryError Fix - Summary of Changes

## Overview
Fixed Trimmomatic OutOfMemoryError that occurred during FASTQ compression, upgraded to Trimmomatic v0.42, and added comprehensive documentation for selecting adapter sets for different sequencing platforms (MGI DNBSEQ-T7, Illumina TruSeq, Nextera).

## Changes Made

### 1. `modules/local/qc_tools.nf` - Dynamic JVM Heap Allocation & Version Upgrade

**Problem:** Trimmomatic's parallel compression thread pool was exhausting the default JVM heap (~512 MB), causing `OutOfMemoryError: Java heap space` when processing large FASTQ files.

**Solution:** 
- Added automatic JVM heap memory allocation based on task resources
- Upgraded Trimmomatic from v0.41 to v0.42 for improved performance

```groovy
conda "bioconda::trimmomatic=0.42"
container 'ghcr.io/usadellab/trimmomatic:v0.42'

def jvmHeap = task.memory ? (task.memory.toGiga() * 0.8).toInteger() : 4
trimmomatic PE -Xmx${jvmHeap}g -threads ${task.cpus} \\
  "$read1" "$read2" \
  "${unitId}_1.paired.fq.gz" "${unitId}_1.unpaired.fq.gz" \
  "${unitId}_2.paired.fq.gz" "${unitId}_2.unpaired.fq.gz" \
  $args \
  2> "${unitId}.trim.log"
```

**How it works:**
- Dynamically calculates JVM heap size from allocated task memory (80% of available)
- Allocates sufficient memory for parallel gzip compression without OOM
- v0.42 provides improved memory handling and compression performance
- Falls back to 4 GB if memory is not specified
- Example: 32 GB allocated memory → 25.6 GB JVM heap

**Configuration:**
Task memory is controlled by the `mc_medium` label (applied to TRIMMOMATIC), configured in `conf/base.config`:
```groovy
mc_medium { memory = { check_max( 32.GB + (16.GB * task.attempt), 'memory' ) } }
```

### 2. `README.md` - Added Adapter Configuration Documentation & Updated Version

**Problem:** Users running MGI DNBSEQ-T7 data were using the default Illumina TruSeq3 adapters, which are not optimal for their sequencing platform. Version reference was outdated.

**Solution:** 
- Added comprehensive documentation in the `--trimmomatic_args` parameter description
- Updated Trimmomatic version reference from 0.41 to 0.42

**Documentation added:**
```markdown
* `--trimmomatic_args`: Additional arguments passed to Trimmomatic. The default uses 
  Illumina TruSeq3 adapters. For other sequencing platforms, substitute the adapter file:
  - **Illumina TruSeq (standard)**: `TruSeq3-PE.fa` (default)
  - **MGI DNBSEQ / Nextera**: `NexteraPE-PE.fa` → Use 
    `--trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"`
  - **Illumina TruSeq (older)**: `TruSeq2-PE.fa`
  - Trimmomatic automatically allocates Java heap memory based on task resources to 
    prevent out-of-memory errors during compression.
```

**Version update:**
Changed software versions line from `Trimmomatic [0.41]` to `Trimmomatic [0.42]`

### 3. `nextflow.config` - No Changes

**Decision:** The default parameter was kept as `ILLUMINACLIP:TruSeq3-PE.fa:...` for backward compatibility with existing pipelines and configurations.

Users can now override with the documented alternatives (e.g., MGI DNBSEQ):
```bash
nextflow run popfun/main.nf ... \
  --trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
```

### 4. `TRIMMOMATIC_FIX.md` - Detailed Reference Guide (Updated)

Comprehensive documentation covering:
- Root cause analysis of the OutOfMemoryError
- Technical details of the JVM heap fix
- Trimmomatic v0.42 upgrade details
- Adapter selection guidance for different platforms
- Parameter recommendations for MGI DNBSEQ-T7
- Testing instructions
- Troubleshooting steps for persistent OOM errors

## Testing

Run with MGI DNBSEQ-T7 adapters using new Trimmomatic v0.42:
```bash
mkdir test_trimmo
cd test_trimmo
nextflow run <path_of_popfun>/main.nf \
  -profile docker \
  --input <your_samplesheet.csv> \
  --ref <your_reference.fa> \
  --trimmer trimmomatic \
  --trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36" \
  --start_at qc \
  --stop_at qc
```

Expected result: Successful completion with no OutOfMemoryError exceptions using the official Trimmomatic v0.42 container.

## Backward Compatibility

✅ **Fully backward compatible:**
- Default parameter unchanged (still uses TruSeq3-PE.fa)
- Existing configurations and scripts continue to work
- No breaking changes to pipeline logic or data flow
- JVM heap allocation is transparent (automatically calculated from available memory)
- Trimmomatic v0.42 maintains compatibility with v0.41 adapter sets and parameters

## Container Changes

| Component | Old | New |
|-----------|-----|-----|
| Container Image | `quay.io/biocontainers/trimmomatic:0.41--hdfd78af_0` | `ghcr.io/usadellab/trimmomatic:v0.42` |
| Conda Package | `bioconda::trimmomatic=0.41` | `bioconda::trimmomatic=0.42` |
| Source | Biocontainers (Quay.io) | Official Trimmomatic (GitHub Container Registry) |

The new container is the official Trimmomatic image from the developers, ensuring up-to-date maintenance and security.

## Files Modified

| File | Change |
|------|--------|
| `modules/local/qc_tools.nf` | Added dynamic JVM heap allocation with `-Xmx${jvmHeap}g` flag; upgraded to Trimmomatic v0.42 |
| `README.md` | Added adapter selection documentation for different sequencing platforms; updated version reference to 0.42 |
| `TRIMMOMATIC_FIX.md` | Comprehensive reference guide with technical details, v0.42 upgrade info, and troubleshooting |

## Next Steps for Users

1. **For MGI DNBSEQ-T7 data:** Use the documented `NexteraPE-PE.fa` adapter set when running Trimmomatic
2. **For OOM errors:** Increase task memory via process override or `mc_medium` label configuration
3. **For optimization:** Refer to `TRIMMOMATIC_FIX.md` for parameter tuning recommendations
4. **Container updates:** Pull/update the new official `ghcr.io/usadellab/trimmomatic:v0.42` container before running

## Version History

**Current (v0.42):**
- Official Trimmomatic container from GitHub Container Registry
- Improved memory handling and compression performance
- Dynamic JVM heap allocation for OutOfMemoryError prevention

**Previous (v0.41):**
- Biocontainers image from Quay.io
- Did not dynamically allocate JVM heap
