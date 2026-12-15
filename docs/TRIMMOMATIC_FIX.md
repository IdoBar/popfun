# Trimmomatic OutOfMemoryError Fix & MGI DNBSEQ Adapter Configuration

## Issue Summary

PopFun's Trimmomatic process was failing with `java.lang.OutOfMemoryError: Java heap space` during the gzip compression of output FASTQ files. Additionally, users need guidance on selecting appropriate adapter sets for different sequencing platforms, including MGI DNBSEQ-T7.

## Root Cause

Trimmomatic's parallel compression thread pool was exhausting the default JVM heap space when compressing large paired-end FASTQ files. The JVM heap was not explicitly configured, leaving Trimmomatic to use its narrow default memory allocation (~512 MB on many systems).

## Solution Applied

### 1. Dynamic JVM Heap Memory Allocation (Fix for OutOfMemoryError)

The `TRIMMOMATIC` process now automatically allocates JVM heap memory based on task resources:

```groovy
def jvmHeap = task.memory ? (task.memory.toGiga() * 0.8).toInteger() : 4
trimmomatic PE -Xmx${jvmHeap}g ...
```

**How it works:**
- Reads the allocated task memory from the process label (default: 32 GB for `mc_medium`)
- Allocates 80% of that to the JVM heap (`-Xmx` flag)
- Falls back to 4 GB if no memory is specified
- Example: 32 GB task memory → 25.6 GB JVM heap

**Configuration via label:**
The task memory is controlled by the process label in `conf/base.config`. The `mc_medium` label is used by TRIMMOMATIC:
```groovy
mc_medium { memory = { check_max( 32.GB + (16.GB * task.attempt), 'memory' ) } }
```

Increase memory if you encounter OOM errors with very large files, or override for specific runs:
```bash
nextflow run popfun/main.nf ... -config custom.config \
  -process.withName:TRIMMOMATIC.memory 48.GB
```

### 2. Upgraded Trimmomatic to v0.42

Updated Trimmomatic from v0.41 to v0.42 for improved performance and bug fixes:

**Changes:**
- Container: `ghcr.io/usadellab/trimmomatic:v0.42` (official Trimmomatic image from GitHub Container Registry)
- Conda: `bioconda::trimmomatic=0.42`
- Updated in [modules/local/qc_tools.nf](../../modules/local/qc_tools.nf)

v0.42 includes improvements in memory handling and compression performance, which complements the JVM heap allocation fix.

### 3. Adapter Configuration Documentation for Different Sequencing Platforms

The default adapter set remains **Illumina TruSeq3** for backward compatibility. However, documentation has been added to help users select appropriate adapters for their sequencing platform:

**Available adapters in Trimmomatic container:**
- `TruSeq2-PE.fa` — Illumina TruSeq (older)
- `TruSeq3-PE.fa` — Illumina TruSeq (standard, default in PopFun)
- `TruSeq3-SE.fa` — Illumina TruSeq (single-end)
- `NexteraPE-PE.fa` — Nextera/MGI DNBSEQ
- `NexteraSE.fa` — Nextera (single-end)

**Selecting adapters for your data:**

| Sequencing Platform | Adapter | Command Example |
|---|---|---|
| Illumina TruSeq (standard) | TruSeq3-PE.fa | `--trimmomatic_args "ILLUMINACLIP:TruSeq3-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"` (default) |
| MGI DNBSEQ-T7 | NexteraPE-PE.fa | `--trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"` |
| Nextera/Nextera XT | NexteraPE-PE.fa | `--trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"` |
| Illumina TruSeq (older) | TruSeq2-PE.fa | `--trimmomatic_args "ILLUMINACLIP:TruSeq2-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"` |

## Default Parameter

**nextflow.config (unchanged):**
```groovy
params {
    trimmomatic_args = "ILLUMINACLIP:TruSeq3-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
}
```

The default remains Illumina TruSeq3 for backward compatibility with existing pipelines.

## Trimmomatic Parameter Reference

For MGI DNBSEQ-T7 data, the recommended parameters are:

| Parameter | Value | Purpose |
|---|---|---|
| `ILLUMINACLIP` | `NexteraPE-PE.fa:2:30:10` | Remove Nextera adapters (2bp mismatch allowed in palindromic reads, 30bp seed match, 10bp min score) |
| `LEADING` | `3` | Remove leading bases below quality 3 |
| `TRAILING` | `3` | Remove trailing bases below quality 3 |
| `SLIDINGWINDOW` | `4:15` | Scan 4bp window, cut if quality drops below Q15 |
| `MINLEN` | `36` | Discard reads shorter than 36 bp after trimming |

**When to adjust:**
- **Higher quality thresholds** (e.g., LEADING:5 TRAILING:5): If contamination or errors are suspected
- **Longer minimum length** (e.g., MINLEN:50): If targeting deeper coverage or variant calling in high-polymorphism regions
- **Shorter minimum length** (e.g., MINLEN:30): If read depth is limiting and you can tolerate short reads
- **Different SLIDINGWINDOW**: Use `SLIDINGWINDOW:5:20` for stricter filtering on marginal-quality data

## Testing the Fix

Run a test with your MGI DNBSEQ data:

```bash
# Test with MGI DNBSEQ adapters (Nextera) and automatic JVM heap allocation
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

Check the Trimmomatic logs in `results/trimmomatic/`:
```bash
ls -lh results/trimmomatic/*.trim.log
cat results/trimmomatic/<sample>.trim.log
```

The log should show successful adapter removal and no OOM errors.

## If You Still See OutOfMemoryErrors

1. **Check task memory allocation:**
   ```bash
   grep -A 5 "mc_medium" conf/base.config
   ```

2. **Override for TRIMMOMATIC specifically:**
   Create a file `trimmo_override.config`:
   ```groovy
   process {
       withName: 'TRIMMOMATIC' {
           memory = 48.GB
           cpus = 4
       }
   }
   ```
   Then run with: `nextflow run ... -config trimmo_override.config`

3. **Increase default memory in conf/base.config:**
   Edit `conf/base.config` and modify the `mc_medium` label:
   ```groovy
   mc_medium { 
       memory = { check_max( 48.GB + (16.GB * task.attempt), 'memory' ) }
   }
   ```

## Files Modified

- `modules/local/qc_tools.nf` — Updated to Trimmomatic v0.42, added dynamic JVM heap allocation (`-Xmx` flag)
- `README.md` — Updated version reference and added documentation with adapter options for different sequencing platforms (MGI DNBSEQ, Nextera, TruSeq, etc.)

## Version History

- **v0.42** (current): Improved memory handling and compression performance; uses official `ghcr.io/usadellab/trimmomatic:v0.42` container
- **v0.41** (previous): Used biocontainers image from Quay.io

## References

- [Trimmomatic Manual](http://www.usadellab.org/cms/?page=trimmomatic)
- [Trimmomatic GitHub (v0.42)](https://github.com/usadellab/Trimmomatic)
- [MGI Tech DNBSEQ Documentation](https://en.mgitech.com/)
- [Nextflow Memory Configuration](https://www.nextflow.io/docs/latest/process.html#memory)


