process SNPEFF_BUILD {
    label 'sc_medium'
    conda "bioconda::snpeff=5.4.0c"
    container 'quay.io/biocontainers/snpeff:5.4.0c--hdfd78af_0'

    input:
    path ref
    path annotation
    path support_script

    output:
    path "snpeff_data", emit: data
    path "snpeff.config", emit: config

    script:
    """
    set -euo pipefail
    python "$support_script" prepare "$ref" "$annotation" snpeff_data
    cp "\$(dirname "\$(readlink -f "\$(command -v snpEff)")")/snpEff.config" snpeff.config
    printf '\\npopfun.genome : PopFun\\n' >> snpeff.config
    snpEff -Xmx${Math.max(1, (task.memory.toGiga() as int) - 1)}g build -gff3 -noCheckCds -noCheckProtein -nodownload -c snpeff.config -dataDir "\$PWD/snpeff_data" popfun
    """
}

process SNPEFF_ANNOTATE {
    tag "$meta.id"
    label 'sc_medium'
    conda "bioconda::snpeff=5.4.0c"
    container 'quay.io/biocontainers/snpeff:5.4.0c--hdfd78af_0'

    input:
    tuple val(meta), path(vcf)
    path data
    path config
    path support_script

    output:
    tuple val(meta), path("${meta.id}.annotated.vcf"), emit: vcf
    path "${meta.id}.snpeff.csv", emit: stats
    path "${meta.id}.gene_summary.tsv", emit: gene_summary
    path "${meta.id}.genes_mqc.*", emit: gene_mqc

    script:
    """
    set -euo pipefail
    snpEff -Xmx${Math.max(1, (task.memory.toGiga() as int) - 1)}g ann -nodownload -c "$config" -dataDir "\$PWD/$data" -csvStats "${meta.id}.snpeff.csv" popfun "$vcf" > "${meta.id}.annotated.vcf"
    python "$support_script" summarize "${meta.id}.annotated.vcf" "${meta.id}.gene_summary.tsv" "${meta.id}.genes"
    """
}

process SNPEFF_COMPRESS {
    tag "$meta.id"
    label 'sc_small'
    conda "bioconda::bcftools=1.24"
    container 'quay.io/biocontainers/bcftools:1.24--h118bc1c_2'

    input:
    tuple val(meta), path(vcf)

    output:
    tuple val(meta), path("${meta.id}.annotated.vcf.gz"), path("${meta.id}.annotated.vcf.gz.tbi"), emit: vcf

    script:
    """
    set -euo pipefail
    bgzip -c "$vcf" > "${meta.id}.annotated.vcf.gz"
    tabix -p vcf "${meta.id}.annotated.vcf.gz"
    """
}
