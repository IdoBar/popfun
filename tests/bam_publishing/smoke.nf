nextflow.enable.dsl = 2

include { SAMTOOLS_SORT_ALIGN } from '../../modules/local/aligners'
include { SAMTOOLS_MERGE; SAMTOOLS_INDEX_INPUT_BAM } from '../../modules/local/bam_tools'

workflow {
    def fixture = file(params.sam_fixture, checkIfExists: true)
    SAMTOOLS_SORT_ALIGN(Channel.of(tuple([id: 'sample', library: 'lib'], fixture)))
    SAMTOOLS_MERGE(SAMTOOLS_SORT_ALIGN.out.bam.map { meta, bam -> tuple([id: meta.id], [bam]) })
    SAMTOOLS_INDEX_INPUT_BAM(SAMTOOLS_SORT_ALIGN.out.bam.map { meta, bam -> tuple([id: 'input', library: 'lib'], bam) })
}
