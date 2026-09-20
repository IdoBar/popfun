// Save as: modules/local/aligners.nf

def canonicalSampleLibraryId = { meta ->
    def sampleId = meta.id?.toString()?.trim()
    def libraryId = meta.library?.toString()?.trim()
    def collapsedSampleId = sampleId

    if (sampleId) {
        def repeatedSampleMatcher = (sampleId =~ /^(.*)_\1$/)
        if (repeatedSampleMatcher.matches()) {
            collapsedSampleId = repeatedSampleMatcher[0][1]
        }
    }

    def sampleLibraryId = (collapsedSampleId && libraryId)
        ? (collapsedSampleId.endsWith("_${libraryId}") ? collapsedSampleId : "${collapsedSampleId}_${libraryId}")
        : (meta.unit_id ?: meta.library ?: meta.id).toString()

    return sampleLibraryId.replaceAll(/[^A-Za-z0-9._-]+/, '_')
}

process BWA_ALIGN {
    tag "${meta.unit_id ?: meta.library ?: meta.id}"
    label 'mc_large'
    conda "bioconda::bwa-mem2=2.3"
    container 'quay.io/biocontainers/bwa-mem2:2.3--he70b90d_0'
    
    input:
        tuple val(meta), path(read1), path(read2)
        path index_dir
        val prefix
        
    output: tuple val(meta), path("*.sam"), emit: sam
    
    script:
    def args = task.ext.args ?: ''
    def unitId = canonicalSampleLibraryId(meta)
    def rg = "@RG\\tID:${meta.id}.${unitId}\\tSM:${meta.id}\\tLB:${unitId}\\tPL:ILLUMINA"
    """
    bwa-mem2 mem -t ${task.cpus} -R '$rg' $args "${index_dir}/${prefix}" "$read1" "$read2" > "${unitId}.sam"
    """
}

process BOWTIE2_ALIGN {
    tag "${meta.unit_id ?: meta.library ?: meta.id}"
    label 'mc_large'
    conda "bioconda::bowtie2=2.5.5"
    container 'quay.io/biocontainers/bowtie2:2.5.5--ha27dd3b_0'

    input:
        tuple val(meta), path(read1), path(read2)
        path index_dir
        val prefix

    output: tuple val(meta), path("*.sam"), emit: sam

    script:
    def args = task.ext.args ?: ''
    def unitId = canonicalSampleLibraryId(meta)
    """
    bowtie2 -x "${index_dir}/${prefix}" -1 "$read1" -2 "$read2" -p ${task.cpus} $args \\
        --rg-id ${meta.id}.${unitId} --rg SM:${meta.id} --rg LB:${unitId} --rg PL:ILLUMINA > "${unitId}.sam"
    """
}

process MINIBWA_ALIGN {
    tag "${meta.unit_id ?: meta.library ?: meta.id}"
    label 'mc_large'
    conda "bioconda::minibwa=0.7"
    container 'quay.io/biocontainers/minibwa:0.7--h118bc1c_0'

    input:
        tuple val(meta), path(read1), path(read2)
        path index_dir
        val prefix

    output: tuple val(meta), path("*.sam"), emit: sam

    script:
    def args = task.ext.args ?: ''
    def unitId = canonicalSampleLibraryId(meta)
    def rg = "@RG\\tID:${meta.id}.${unitId}\\tSM:${meta.id}\\tLB:${unitId}\\tPL:ILLUMINA"
    """
    minibwa map -t ${task.cpus} -R '$rg' $args "${index_dir}/${prefix}" "$read1" "$read2" > "${unitId}.sam"
    """
}

process SAMTOOLS_SORT_ALIGN {
    tag "${meta.unit_id ?: meta.library ?: meta.id}"
    label 'mc_medium'
    conda "bioconda::samtools=1.24"
    container 'quay.io/biocontainers/samtools:1.24--h9dcdb79_1'

    input:
        tuple val(meta), path(sam)

    output:
        tuple val(meta), path("*.sorted.bam"), emit: bam
        tuple val(meta), path("*.sorted.bam.bai"), emit: bai

    script:
    def unitId = canonicalSampleLibraryId(meta)
    """
    samtools sort -@ ${task.cpus} -o "${unitId}.sorted.bam" "$sam"
    samtools index -@ ${task.cpus} "${unitId}.sorted.bam"
    """
}