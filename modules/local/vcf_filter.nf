process VCF_FILTER {
    tag "$meta.id"
    label 'sc_medium'
    conda "bioconda::bcftools=1.24"
    container 'quay.io/biocontainers/bcftools:1.24--h118bc1c_2'
    input: tuple val(meta), path(vcf)
    output:
        tuple val(meta), path("${meta.id == 'population' ? 'fb_pop' : (meta.id == 'merged' ? 'fb_merged' : meta.id)}.Q${params.filter_qual == null ? 'NA' : params.filter_qual}.poly.vcf.gz"), emit: filtered_vcf
        tuple val(meta), path("${meta.id == 'population' ? 'fb_pop' : (meta.id == 'merged' ? 'fb_merged' : meta.id)}.Q${params.filter_qual == null ? 'NA' : params.filter_qual}.poly.vcf.gz.tbi"), emit: filtered_vcf_tbi
        tuple val(meta), path("${meta.id == 'population' ? 'fb_pop' : (meta.id == 'merged' ? 'fb_merged' : meta.id)}.snps.Q${params.filter_qual == null ? 'NA' : params.filter_qual}.poly.vcf.gz"), emit: snps_vcf
        tuple val(meta), path("${meta.id == 'population' ? 'fb_pop' : (meta.id == 'merged' ? 'fb_merged' : meta.id)}.indels.Q${params.filter_qual == null ? 'NA' : params.filter_qual}.poly.vcf.gz"), emit: indels_vcf
    def genotype_filter_terms = []
    if (params.mask_hetero) genotype_filter_terms << "GT=='het'"
    if (params.filter_ind_dp != null) genotype_filter_terms << "FMT/DP<${params.filter_ind_dp}"
    if (params.filter_ind_gq != null) genotype_filter_terms << "FMT/GQ<${params.filter_ind_gq}"
    def genotype_filter_expr = genotype_filter_terms ? genotype_filter_terms.join(' || ') : '0'
    def site_filter_terms = []
    if (params.filter_qual != null) site_filter_terms << "QUAL>=${params.filter_qual}"
    if (params.filter_min_dp != null) site_filter_terms << "INFO/DP>=${params.filter_min_dp}"
    if (params.filter_max_dp != null) site_filter_terms << "INFO/DP<=${params.filter_max_dp}"
    if (params.filter_monomorphic) {
        site_filter_terms << "COUNT(GT='ref')>=1"
        site_filter_terms << "COUNT(GT='alt')>=1"
    }
    if (params.filter_min_maf != null) site_filter_terms << "MAF>=${params.filter_min_maf}"
    if (params.filter_min_mac != null) site_filter_terms << "MAC>=${params.filter_min_mac}"
    if (params.filter_f_missing != null) site_filter_terms << "F_MISSING<=${params.filter_f_missing}"
    def site_filter_expr = site_filter_terms ? site_filter_terms.join(' && ') : '1'
    def qual_label = params.filter_qual == null ? 'NA' : params.filter_qual
    script:
    """
    canonical_id="${meta.id}"
    if [[ "\$canonical_id" == "population" ]]; then
        canonical_id="fb_pop"
    elif [[ "\$canonical_id" == "merged" ]]; then
        canonical_id="fb_merged"
    fi

    bcftools filter -S . -e "${genotype_filter_expr}" "$vcf" | \
    bcftools +fill-tags -- -t AN,AC,AF,F_MISSING,'DP:1=int(sum(FORMAT/DP))' | \
    bcftools view -i "${site_filter_expr}" \
    -O z -o "\$canonical_id.Q${qual_label}.poly.vcf.gz" --write-index=tbi
    
    # bcftools index -t "\$canonical_id.Q${qual_label}.poly.vcf.gz"

    bcftools view -v snps "\$canonical_id.Q${qual_label}.poly.vcf.gz" | \
    bcftools +fill-tags --write-index=tbi -O z -o "\$canonical_id.snps.Q${qual_label}.poly.vcf.gz" \
        -- -t AN,AC,AF,F_MISSING,'DP:1=int(sum(FORMAT/DP))'

    # bcftools index -t "\$canonical_id.snps.Q${qual_label}.poly.vcf.gz"

    bcftools view -v indels "\$canonical_id.Q${qual_label}.poly.vcf.gz" | \
    bcftools +fill-tags --write-index=tbi -O z -o "\$canonical_id.indels.Q${qual_label}.poly.vcf.gz" \
        -- -t AN,AC,AF,F_MISSING,'DP:1=int(sum(FORMAT/DP))'

    # bcftools index -t "\$canonical_id.indels.Q${qual_label}.poly.vcf.gz"
    """
}
