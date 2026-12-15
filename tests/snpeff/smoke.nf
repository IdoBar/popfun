nextflow.enable.dsl = 2
params.fixture_gff = null
params.fixture_vcf = null
include { SNPEFF_BUILD; SNPEFF_ANNOTATE; SNPEFF_COMPRESS } from '../../modules/local/snpeff'
include { MULTIQC } from '../../modules/local/multiqc'
include { GFF_TO_BED } from '../../modules/local/annotation_prep'

workflow {
    def root = file("$projectDir/../..").toRealPath()
    def fixtures = "$root/tests/snpeff"
    def annotation = file(params.fixture_gff ?: "$fixtures/genes.gff3")
    GFF_TO_BED(Channel.value(annotation))
    SNPEFF_BUILD(
        Channel.value(file("$fixtures/reference.fa")),
        Channel.value(annotation),
        Channel.value(file("$root/bin/snpeff_support.py"))
    )
    SNPEFF_ANNOTATE(
        Channel.of(tuple([id: 'fixture'], file(params.fixture_vcf ?: "$fixtures/input.vcf"))),
        SNPEFF_BUILD.out.data,
        SNPEFF_BUILD.out.config,
        Channel.value(file("$root/bin/snpeff_support.py"))
    )
    SNPEFF_COMPRESS(SNPEFF_ANNOTATE.out.vcf)
    MULTIQC(
        SNPEFF_ANNOTATE.out.stats.mix(SNPEFF_ANNOTATE.out.gene_mqc).collect(),
        file("$root/assets/multiqc_config.yaml"),
        file("$root/assets/popfun.png")
    )
}
