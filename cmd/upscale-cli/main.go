// Copyright (c) 2026 Michael Lechner
// MIT License

package main

import (
	"bytes"
	"context"
	"embed"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"

	"upscale-service/internal/upscaler"
)

//go:embed assets/*
var assets embed.FS

func main() {
	input := flag.String("i", "", "Input image path")
	output := flag.String("o", "upscaled.png", "Output image path")
	scale := flag.Int("s", 4, "Upscale factor (2, 3, 4)")
	model := flag.String("n", "realesrgan-x4plus", "Model name")
	tileSize := flag.Int("t", 512, "Tile size")
	gpuID := flag.Int("g", 0, "GPU ID (-1 for CPU)")
	listModels := flag.Bool("list", false, "List embedded models")
	help := flag.Bool("h", false, "Show help")

	flag.Parse()

	if *help || (*input == "" && !*listModels) {
		flag.Usage()
		return
	}

	// 1. Setup local environment
	home, _ := os.UserHomeDir()
	baseDir := filepath.Join(home, ".mlcupscale-cli")
	binDir := filepath.Join(baseDir, "bin")
	modelDir := filepath.Join(baseDir, "models")

	if *listModels {
		fmt.Println("Embedded models:")
		entries, _ := assets.ReadDir("assets/models")
		for _, e := range entries {
			if strings.HasSuffix(e.Name(), ".param") {
				fmt.Printf("  - %s\n", strings.TrimSuffix(e.Name(), ".param"))
			}
		}
		return
	}

	fmt.Printf("Preparing environment in %s...\n", baseDir)
	if err := extractAssets(binDir, modelDir); err != nil {
		fmt.Fprintf(os.Stderr, "Error preparing environment: %v\n", err)
		os.Exit(1)
	}

	// 2. Initialize Upscaler
	binaryName := "realesrgan-ncnn-vulkan"
	if runtime.GOOS == "windows" {
		binaryName += ".exe"
	}
	binPath := filepath.Join(binDir, binaryName)

	cfg := upscaler.Config{
		BinaryPath:   binPath,
		ModelsPath:   modelDir,
		DefaultModel: "realesrgan-x4plus",
		DefaultScale: 4,
		Threads:      "1:2:2",
		EnableGPU:    *gpuID >= 0,
		GPUID:        *gpuID,
	}

	svc := upscaler.NewService(cfg)

	// 3. Run Upscale
	req := upscaler.Request{
		InputPath:  *input,
		OutputPath: *output,
		Scale:      *scale,
		ModelName:  *model,
		TileSize:   *tileSize,
	}

	fmt.Printf("Upscaling %s (%dx) using %s...\n", *input, *scale, *model)

	onProgress := func(p int) {
		fmt.Printf("\rProgress: %d%%   ", p)
	}

	ctx := context.Background()
	result, err := svc.Upscale(ctx, req, onProgress)
	if err != nil {
		fmt.Fprintf(os.Stderr, "\nError: %v\n", err)
		os.Exit(1)
	}

	fmt.Printf("\nDone! Saved to %s (took %.2fs)\n", result.OutputPath, result.Duration.Seconds())
}

func extractAssets(binDir, modelDir string) error {
	os.MkdirAll(binDir, 0755)
	os.MkdirAll(modelDir, 0755)

	// Extract Binaries
	binSuffix := ""
	if runtime.GOOS == "windows" {
		binSuffix = ".exe"
	} else if runtime.GOOS == "darwin" {
		binSuffix = "-macos"
	}
	
	srcBin := "assets/bin/realesrgan-ncnn-vulkan" + binSuffix
	dstBin := filepath.Join(binDir, "realesrgan-ncnn-vulkan")
	if runtime.GOOS == "windows" {
		dstBin += ".exe"
	}

	if err := copyEmbed(srcBin, dstBin, 0755); err != nil {
		return fmt.Errorf("failed to extract binary: %w", err)
	}

	// Extract Models
	entries, err := assets.ReadDir("assets/models")
	if err != nil {
		return err
	}

	for _, e := range entries {
		// Use simple string joining with / for embedded FS
		src := "assets/models/" + e.Name()
		dst := filepath.Join(modelDir, e.Name())
		if err := copyEmbed(src, dst, 0644); err != nil {
			return fmt.Errorf("failed to extract model %s: %w", e.Name(), err)
		}
	}

	return nil
}

// copyEmbed extracts an embedded file to dst so that two runs at once
// cannot break each other.
//
// It used to overwrite dst on every start with os.WriteFile. While a
// second run was still executing realesrgan-ncnn-vulkan, that failed
// with "text file busy" and the new run exited 1 (seen in the
// OpticScript showcase render, B-20260930-01 there). Now:
//   - an identical file is left alone (the common case),
//   - a different one is written to a temp name and renamed over dst;
//     the rename is atomic and allowed while the old file runs (Unix).
func copyEmbed(src, dst string, mode os.FileMode) error {
	data, err := assets.ReadFile(src)
	if err != nil {
		return err
	}
	if cur, err := os.ReadFile(dst); err == nil && bytes.Equal(cur, data) {
		return nil
	}

	tmp, err := os.CreateTemp(filepath.Dir(dst), filepath.Base(dst)+".tmp-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name()) // no-op after a successful rename
	if _, err := tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Chmod(tmp.Name(), mode); err != nil {
		return err
	}
	if err := os.Rename(tmp.Name(), dst); err != nil {
		// Windows refuses to replace a running .exe. The old copy still
		// works; a newer one arrives with the next run that finds it idle.
		if _, statErr := os.Stat(dst); statErr == nil {
			fmt.Fprintf(os.Stderr, "note: keeping %s (in use): %v\n", dst, err)
			return nil
		}
		return err
	}
	return nil
}

