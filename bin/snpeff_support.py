#!/usr/bin/env python3
import argparse
import csv
import gzip
import json
import shutil
from collections import defaultdict
from pathlib import Path


def prepare(reference, annotation, data_dir):
    lengths = {}
    name = None
    with open(reference) as fasta:
        for line in fasta:
            if line.startswith(">"):
                name = line[1:].split()[0]
                if name in lengths:
                    raise ValueError(f"Duplicate reference sequence: {name}")
                lengths[name] = 0
            elif line.strip():
                if name is None:
                    raise ValueError("Reference FASTA has sequence before its first header")
                lengths[name] += len(line.strip())
    if not lengths:
        raise ValueError("Reference FASTA contains no sequences")

    genome_dir = Path(data_dir) / "popfun"
    genome_dir.mkdir(parents=True)
    shutil.copyfile(reference, genome_dir / "sequences.fa")
    opener = gzip.open if str(annotation).lower().endswith(".gz") else open
    genes = set()
    transcripts = {}
    features = 0
    with opener(annotation, "rt") as source, open(genome_dir / "genes.gff", "w") as target:
        for number, line in enumerate(source, 1):
            if line.startswith("##FASTA"):
                break
            target.write(line)
            if not line.strip() or line.startswith("#"):
                continue
            fields = line.rstrip("\r\n").split("\t")
            if len(fields) != 9:
                raise ValueError(f"GFF3 line {number}: expected nine tab-separated fields")
            chrom, _, feature, start, end, _, _, _, attributes = fields
            if chrom not in lengths:
                raise ValueError(f"GFF3 line {number}: contig {chrom!r} is absent from the reference")
            try:
                start, end = int(start), int(end)
            except ValueError as exc:
                raise ValueError(f"GFF3 line {number}: invalid coordinates") from exc
            if start < 1 or end < start or end > lengths[chrom]:
                raise ValueError(f"GFF3 line {number}: coordinates outside reference contig {chrom!r}")
            attrs = {}
            for entry in attributes.split(";"):
                if entry == ".":
                    continue
                if entry:
                    key, sep, value = entry.partition("=")
                    if not sep:
                        raise ValueError(f"GFF3 line {number}: invalid attribute {entry!r}")
                    attrs[key] = value
            if feature.lower() == "gene":
                if not attrs.get("ID"):
                    raise ValueError(f"GFF3 line {number}: gene has no ID")
                genes.add(attrs["ID"])
            elif feature.lower() in {
                "mrna", "transcript", "trna", "rrna", "ncrna", "snrna",
                "snorna", "mirna", "pseudogenic_transcript",
            }:
                if not attrs.get("ID") or not attrs.get("Parent"):
                    raise ValueError(f"GFF3 line {number}: transcript requires ID and Parent")
                transcripts[attrs["ID"]] = attrs["Parent"].split(",")
            features += 1
    if not features or not genes or not transcripts:
        raise ValueError("GFF3 must contain genes and transcripts with ID/Parent relationships")
    if not any(parent in genes for parents in transcripts.values() for parent in parents):
        raise ValueError("GFF3 transcript parents do not match any gene ID")


def summarize(vcf, summary, multiqc):
    genes = defaultdict(lambda: {"names": set(), "alleles": set(), "impacts": defaultdict(set), "effects": defaultdict(set)})
    with open(vcf) as source:
        for line in source:
            if line.startswith("#"):
                continue
            fields = line.rstrip("\n").split("\t")
            if len(fields) < 8:
                raise ValueError("Invalid VCF record")
            chrom, pos, _, ref, _, _, _, info = fields[:8]
            anns = next((item[4:] for item in info.split(";") if item.startswith("ANN=")), "")
            for ann in filter(None, anns.split(",")):
                parts = ann.split("|")
                if len(parts) < 5:
                    raise ValueError(f"Malformed SnpEff ANN at {chrom}:{pos}")
                alt, effects, impact, name, gene_id = parts[:5]
                if not gene_id or "intergenic_region" in effects.split("&"):
                    continue
                if not alt or not impact:
                    raise ValueError(f"Incomplete SnpEff ANN at {chrom}:{pos}")
                allele = (chrom, pos, ref, alt)
                gene = genes[gene_id]
                if name:
                    gene["names"].add(name)
                gene["alleles"].add(allele)
                gene["impacts"][impact].add(allele)
                for effect in filter(None, effects.split("&")):
                    gene["effects"][effect].add(allele)

    rows = []
    for gene_id, gene in genes.items():
        rows.append([
            gene_id, ",".join(sorted(gene["names"])), len(gene["alleles"]),
            *(len(gene["impacts"][impact]) for impact in ("HIGH", "MODERATE", "LOW", "MODIFIER")),
            ";".join(f"{effect}:{len(alleles)}" for effect, alleles in sorted(gene["effects"].items())),
        ])
    rows.sort(key=lambda row: (-row[2], row[0]))
    header = ["gene_id", "gene_name", "alleles", "HIGH", "MODERATE", "LOW", "MODIFIER", "consequences"]
    with open(summary, "w", newline="") as output:
        writer = csv.writer(output, delimiter="\t", lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)

    if rows:
        data = {
            "id": "popfun_snpeff_genes",
            "section_name": "SnpEff gene summary",
            "description": "Top 50 genes by distinct annotated alleles. Counts are deduplicated across transcripts; impact categories can overlap.",
            "plot_type": "table",
            "pconfig": {"id": "popfun_snpeff_genes_table", "title": "Annotated alleles by gene"},
            "data": {
                row[0]: dict(zip(header[1:7], row[1:7]))
                for row in rows[:50]
            },
        }
        with open(multiqc + "_mqc.json", "w") as output:
            json.dump(data, output)
    else:
        with open(multiqc + "_mqc.html", "w") as output:
            output.write("<!--\nid: 'popfun_snpeff_genes'\nsection_name: 'SnpEff gene summary'\n-->\n"
                         "<p>No variants with gene IDs were annotated.</p>\n")


def main():
    parser = argparse.ArgumentParser()
    subparsers = parser.add_subparsers(dest="command", required=True)
    prep = subparsers.add_parser("prepare")
    prep.add_argument("reference")
    prep.add_argument("annotation")
    prep.add_argument("data_dir")
    summary = subparsers.add_parser("summarize")
    summary.add_argument("vcf")
    summary.add_argument("summary")
    summary.add_argument("multiqc")
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.reference, args.annotation, args.data_dir)
    else:
        summarize(args.vcf, args.summary, args.multiqc)


if __name__ == "__main__":
    main()
