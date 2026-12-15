import gzip
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("snpeff_support", ROOT / "bin" / "snpeff_support.py")
support = importlib.util.module_from_spec(spec)
spec.loader.exec_module(support)


class SnpEffSupportTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.path = Path(self.tmp.name)
        self.addCleanup(self.tmp.cleanup)

    def test_prepare_gzip_with_embedded_fasta(self):
        annotation = self.path / "genes.gff3.gz"
        gff = (ROOT / "tests" / "snpeff" / "genes.gff3").read_text()
        with gzip.open(annotation, "wt") as out:
            out.write(gff + "chr1\ttest\tregion\t1\t87\t.\t+\t.\t.\n##FASTA\n>chr1\nAAA\n")
        support.prepare(ROOT / "tests" / "snpeff" / "reference.fa", annotation, self.path / "data")
        prepared = (self.path / "data" / "popfun" / "genes.gff").read_text()
        self.assertNotIn("##FASTA", prepared)
        self.assertIn("\tregion\t", prepared)

    def test_prepare_rejects_mismatched_contigs(self):
        annotation = self.path / "genes.gff3"
        annotation.write_text((ROOT / "tests" / "snpeff" / "genes.gff3").read_text().replace("chr1", "other"))
        with self.assertRaisesRegex(ValueError, "absent from the reference"):
            support.prepare(ROOT / "tests" / "snpeff" / "reference.fa", annotation, self.path / "data")

    def test_prepare_rejects_invalid_gene_models(self):
        annotation = self.path / "genes.gff3"
        annotation.write_text((ROOT / "tests" / "snpeff" / "genes.gff3").read_text().replace("Parent=gene1", "Parent=missing"))
        with self.assertRaisesRegex(ValueError, "parents do not match"):
            support.prepare(ROOT / "tests" / "snpeff" / "reference.fa", annotation, self.path / "data")

    def test_summary_deduplicates_transcripts_and_counts_alleles(self):
        vcf = self.path / "input.vcf"
        vcf.write_text(
            "#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO\n"
            "chr1\t4\t.\tA\tT,G\t.\tPASS\tANN="
            "T|stop_gained|HIGH|Example|gene1|transcript|t1,"
            "T|stop_gained&splice_region_variant|HIGH|Example|gene1|transcript|t2,"
            "G|missense_variant|MODERATE|Example|gene1|transcript|t1,"
            "G|intergenic_region|MODIFIER|Example|fake|intergenic|\n"
            "chr1\t10\t.\tG\tGT\t.\tPASS\tANN=GT|frameshift_variant|HIGH|Example|gene1|transcript|t1\n"
        )
        summary = self.path / "summary.tsv"
        support.summarize(vcf, summary, str(self.path / "genes"))
        self.assertEqual(
            summary.read_text().splitlines()[1],
            "gene1\tExample\t3\t2\t1\t0\t0\tframeshift_variant:1;missense_variant:1;splice_region_variant:1;stop_gained:1",
        )
        data = json.loads((self.path / "genes_mqc.json").read_text())["data"]
        self.assertEqual(data["gene1"]["alleles"], 3)
        self.assertNotIn("fake", data)

    def test_empty_summary_has_explicit_multiqc_section(self):
        summary = self.path / "summary.tsv"
        support.summarize(ROOT / "tests" / "snpeff" / "empty.vcf", summary, str(self.path / "genes"))
        self.assertEqual(len(summary.read_text().splitlines()), 1)
        self.assertIn("No variants", (self.path / "genes_mqc.html").read_text())

    def test_multiqc_table_limits_to_top_50(self):
        vcf = self.path / "input.vcf"
        annotations = ",".join(f"T|missense_variant|MODERATE|G{i}|g{i:02}|transcript|t{i}" for i in range(51))
        vcf.write_text(f"#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO\nchr1\t4\t.\tA\tT\t.\tPASS\tANN={annotations}\n")
        summary = self.path / "summary.tsv"
        support.summarize(vcf, summary, str(self.path / "genes"))
        data = json.loads((self.path / "genes_mqc.json").read_text())["data"]
        self.assertEqual(len(summary.read_text().splitlines()), 52)
        self.assertEqual(len(data), 50)
        self.assertNotIn("g50", data)


if __name__ == "__main__":
    unittest.main()
