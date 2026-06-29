# MNIST CNN Inference Accelerator

Hardware acceleration of convolutional neural network inference on the MNIST handwritten digit dataset, implemented in SystemVerilog and deployed on a DE1-SoC FPGA.

## Overview

This project implements a parallel RTL accelerator for CNN inference targeting the MNIST dataset. The design accelerates the convolution, pooling and fully connected layers of a trained neural network entirely in hardware, replacing software-based inference with a dedicated datapath for improved throughput.

The CNN was first trained in PyTorch to establish golden reference outputs, then the trained weights and activations were quantized and ported to fixed-point for hardware implementation.

## Architecture

- **Convolution Engine:** Parallel multiply-accumulate (MAC) units performing 2D convolution across input feature maps
- **Pooling Layer:** Max or average pooling implemented in hardware to downsample feature maps
- **Fully Connected Layer:** Matrix-vector multiplication producing final digit classification
- **Control Logic:** FSM-based controller sequencing data flow between layers and managing on-chip memory access
- **Memory Interface:** On-chip storage for weights, biases and intermediate activations

## Tools and Platform

| Tool | Purpose |
|------|---------|
| SystemVerilog | RTL design |
| ModelSim | Functional simulation and verification |
| Quartus Prime | FPGA synthesis, place and route, timing analysis |
| DE1-SoC (Cyclone V) | Target FPGA platform |
| PyTorch | CNN training and golden reference generation |
| Python | Weight extraction, quantization scripts, test vector generation |

## Verification

Functional verification was performed by comparing hardware inference outputs against PyTorch golden reference data. Self-checking SystemVerilog testbenches fed the same input images to both the RTL and the PyTorch model, then compared the final classification outputs and intermediate layer activations to confirm correctness.

## Quantization Challenges

The most significant challenge in this project was the accuracy loss introduced by fixed-point quantization when porting the trained PyTorch model to hardware.

### The Problem

Neural network training in PyTorch uses FP32 arithmetic, where weights and activations span a wide dynamic range with high precision. Moving to fixed-point for hardware implementation requires choosing a bit width and a scale factor (the position of the binary point) that maps the floating-point range into integer representation. This mapping inherently discards information.

### Scale Factor Mismatch

Each layer in the network operates on values with a different dynamic range. Convolution layer weights might cluster around small values (e.g. ±0.1), while activations after ReLU can span a much larger range. A single global scale factor cannot adequately represent both — using a scale tuned for weights clips large activations, while a scale tuned for activations wastes precision on small weights.

When we initially applied a uniform quantization scheme across all layers, the accumulated rounding errors compounded through the network. Small errors in early convolution layers propagated and amplified through subsequent layers, resulting in dramatically degraded classification accuracy compared to the floating-point baseline.

### Cascading Precision Loss

The core issue is that every fixed-point multiply-accumulate operation introduces a rounding error, and convolution layers perform hundreds of such operations per output pixel. These errors accumulate across the spatial dimensions of each feature map and then cascade forward into the next layer. By the time values reach the fully connected classification layer, the cumulative quantization noise was large enough to shift the argmax output, causing misclassifications on digits that the floating-point model handled correctly.



## Results

The accelerator was synthesized and validated on the DE1-SoC FPGA. Timing analysis confirmed the design met the target clock frequency, and system-level validation demonstrated correct digit classification on test images after quantization calibration.
