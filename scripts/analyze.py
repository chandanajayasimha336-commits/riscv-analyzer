import os
import shutil
import subprocess
import pandas as pd
import matplotlib.pyplot as plt

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COMMON_DIR = os.path.join(ROOT_DIR, "common")
SC_DIR = os.path.join(ROOT_DIR, "single_cycle")
PIPE_DIR = os.path.join(ROOT_DIR, "pipelined")
BENCH_DIR = os.path.join(ROOT_DIR, "benchmarks")
SCRIPTS_DIR = os.path.join(ROOT_DIR, "scripts")

BENCHMARKS = {
    "ALU-Heavy": "alu_test.hex",
    "Hazard-Heavy": "hazard_test.hex",
    "Branch-Heavy": "branch_test.hex",
}

# Realistic clock period ratio: 5-stage pipeline runs ~3.5x faster clock than single-cycle
SINGLE_CYCLE_CLK_NS = 10.0  # 100 MHz
PIPELINED_CLK_NS = 2.8      # ~357 MHz


def run_cmd(cmd, cwd):
    subprocess.run(cmd, cwd=cwd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def compile_cores():
    common_srcs = [
        os.path.join(COMMON_DIR, f)
        for f in ["alu.v", "regfile.v", "imem.v", "dmem.v", "control.v"]
    ]

    run_cmd(
        ["iverilog", "-o", "sc.vvp", "single_cycle_top.v", "sc_tb.v"] + common_srcs,
        cwd=SC_DIR,
    )
    run_cmd(
        [
            "iverilog",
            "-o",
            "pipe.vvp",
            "pipelined_top.v",
            "forwarding_unit.v",
            "hazard_unit.v",
            "pipe_tb.v",
        ]
        + common_srcs,
        cwd=PIPE_DIR,
    )


def run_benchmarks():
    compile_cores()
    records = []

    for label, hex_file in BENCHMARKS.items():
        src_hex = os.path.join(BENCH_DIR, hex_file)

        # 1. Run Single-Cycle Core
        shutil.copyfile(src_hex, os.path.join(SC_DIR, "program.hex"))
        run_cmd(["vvp", "sc.vvp"], cwd=SC_DIR)
        sc_df = pd.read_csv(os.path.join(SC_DIR, "sc_results.csv"))

        # 2. Run 5-Stage Pipelined Core
        shutil.copyfile(src_hex, os.path.join(PIPE_DIR, "program.hex"))
        run_cmd(["vvp", "pipe.vvp"], cwd=PIPE_DIR)
        pipe_df = pd.read_csv(os.path.join(PIPE_DIR, "pipe_results.csv"))

        sc_cycles = int(sc_df["cycles"].iloc[0])
        sc_inst = int(sc_df["instructions"].iloc[0])
        pipe_cycles = int(pipe_df["cycles"].iloc[0])
        pipe_inst = int(pipe_df["instructions"].iloc[0])
        stalls = int(pipe_df["stalls"].iloc[0])
        flushes = int(pipe_df["flushes"].iloc[0])

        sc_cpi = round(sc_cycles / max(sc_inst, 1), 2)
        pipe_cpi = round(pipe_cycles / max(pipe_inst, 1), 2)

        sc_time_ns = sc_cycles * SINGLE_CYCLE_CLK_NS
        pipe_time_ns = pipe_cycles * PIPELINED_CLK_NS
        speedup = round(sc_time_ns / max(pipe_time_ns, 0.1), 2)

        records.append(
            {
                "Workload": label,
                "SC_Cycles": sc_cycles,
                "Pipe_Cycles": pipe_cycles,
                "SC_CPI": sc_cpi,
                "Pipe_CPI": pipe_cpi,
                "Stalls": stalls,
                "Flushes": flushes,
                "Execution_Speedup": speedup,
            }
        )

    return pd.DataFrame(records)


def generate_plots(df):
    fig, axes = plt.subplots(1, 3, figsize=(15, 4.8))
    x = range(len(df))
    width = 0.35

    # Plot 1: Clock Cycles Comparison
    axes[0].bar([i - width / 2 for i in x], df["SC_Cycles"], width, label="Single-Cycle", color="#4C72B0")
    axes[0].bar([i + width / 2 for i in x], df["Pipe_Cycles"], width, label="5-Stage Pipelined", color="#55A868")
    axes[0].set_title("Total Clock Cycles")
    axes[0].set_xticks(list(x))
    axes[0].set_xticklabels(df["Workload"])
    axes[0].set_ylabel("Cycles")
    axes[0].legend()

    # Plot 2: Stalls & Flushes in Pipelined Core
    axes[1].bar([i - width / 2 for i in x], df["Stalls"], width, label="Load-Use Stalls", color="#DD8452")
    axes[1].bar([i + width / 2 for i in x], df["Flushes"], width, label="Branch Flushes", color="#C44E52")
    axes[1].set_title("Pipeline Hazard Penalties")
    axes[1].set_xticks(list(x))
    axes[1].set_xticklabels(df["Workload"])
    axes[1].set_ylabel("Penalty Cycles")
    axes[1].legend()

    # Plot 3: Effective Execution Speedup
    bars = axes[2].bar(df["Workload"], df["Execution_Speedup"], color="#8172B3", width=0.5)
    axes[2].axhline(1.0, color="gray", linestyle="--", linewidth=1)
    axes[2].set_title("Effective Speedup (Time-Based)")
    axes[2].set_ylabel("Speedup (x)")
    for bar in bars:
        yval = bar.get_height()
        axes[2].text(bar.get_x() + bar.get_width() / 2, yval + 0.05, f"{yval}x", ha="center", fontweight="bold")

    plt.tight_layout()
    out_img = os.path.join(SCRIPTS_DIR, "performance_comparison.png")
    plt.savefig(out_img, dpi=300)
    print(f"\nSaved comparison chart to: {out_img}")


if __name__ == "__main__":
    summary_df = run_benchmarks()
    print("\n=== RISC-V PIPELINE PERFORMANCE SUMMARY ===")
    print(summary_df.to_string(index=False))

    out_csv = os.path.join(SCRIPTS_DIR, "summary_report.csv")
    summary_df.to_csv(out_csv, index=False)
    generate_plots(summary_df)