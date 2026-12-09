# PopFun Trimmomatic - Quick Reference Card

## ✅ OutOfMemoryError Fixed
Trimmomatic now automatically allocates JVM heap memory based on available resources.

## 🔄 Version Updated
**Old:** v0.41 (Biocontainers)  
**New:** v0.42 (Official)  
Container: `ghcr.io/usadellab/trimmomatic:v0.42`

## 🧬 Adapter Selection by Platform

### MGI DNBSEQ-T7 (Recommended Adapters)
```bash
--trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
```

### Nextera / Nextera XT
```bash
--trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
```

### Illumina TruSeq (Standard) - DEFAULT
```bash
--trimmomatic_args "ILLUMINACLIP:TruSeq3-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
```

### Illumina TruSeq (Older)
```bash
--trimmomatic_args "ILLUMINACLIP:TruSeq2-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
```

## 📋 Full Example Command

For MGI DNBSEQ-T7 data with automatic OOM prevention:
```bash
mkdir test_trimmo
cd test_trimmo
nextflow run /path/to/popfun/main.nf \
  -profile docker \
  --input samplesheet.csv \
  --ref reference.fa \
  --trimmer trimmomatic \
  --trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36" \
  --start_at qc \
  --stop_at qc
```

## 🔧 Parameter Tuning

| Issue | Solution |
|-------|----------|
| **OutOfMemory errors** | Increase `mc_medium.memory` in `conf/base.config` or use `-process.withName:TRIMMOMATIC.memory 48.GB` |
| **Low quality reads** | Increase quality thresholds: `LEADING:5 TRAILING:5` |
| **Short reads** | Decrease `MINLEN` (e.g., `MINLEN:30` instead of `36`) |
| **Short read length critical** | Increase `MINLEN` (e.g., `MINLEN:50`) and reduce `SLIDINGWINDOW:5:20` |

## 📖 Documentation

- **TRIMMOMATIC_FIX.md** - Detailed technical documentation
- **CHANGES_SUMMARY.md** - Summary of all changes
- **IMPLEMENTATION_NOTES.md** - Implementation details and validation results

## ✨ Key Improvements

✅ OutOfMemoryError fixed with dynamic JVM heap allocation  
✅ Upgraded to Trimmomatic v0.42 (official)  
✅ Clear adapter guidance for different sequencing platforms  
✅ Fully backward compatible (default unchanged)  
✅ Automatic memory management (no manual configuration needed)

## 🚀 For Your MGI DNBSEQ-T7 Data

Replace the default adapters:
```bash
# Remove this if it's in your command:
# --trimmomatic_args "ILLUMINACLIP:TruSeq3-PE.fa:..."

# Add this instead:
--trimmomatic_args "ILLUMINACLIP:NexteraPE-PE.fa:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36"
```

That's it! The JVM memory allocation happens automatically.
