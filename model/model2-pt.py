"""
Utility script to:
1. Train a simple MNIST CNN in PyTorch
2. Preview trained model weights in human-readable form
3. Quantize to 8-bit INT8 static quantization and save
4. Evaluate quantized model accuracy using proper calibration
5. Export quantized weights to Quartus-compatible .mif files for FPGA initialization
"""

import torch
# Use QNNPACK on platforms without FBGEMM (e.g., macOS/ARM)
torch.backends.quantized.engine = 'qnnpack'
import torch.nn as nn
import torch.optim as optim
from torchvision import datasets, transforms
import numpy as np
import pathlib

# --- 1) Data loading & preprocessing ---
transform = transforms.Compose([
    transforms.ToTensor(),
    transforms.Lambda(lambda x: (x > 0.5).float())
])
train_dataset = datasets.MNIST('data', train=True, download=True, transform=transform)
test_dataset  = datasets.MNIST('data', train=False, transform=transform)
train_loader  = torch.utils.data.DataLoader(train_dataset, batch_size=128, shuffle=True)
test_loader   = torch.utils.data.DataLoader(test_dataset, batch_size=128, shuffle=False)

# --- 2) Model definition ---
class Net(nn.Module):
    def __init__(self):
        super(Net, self).__init__()
        self.conv   = nn.Conv2d(1, 12, kernel_size=3, padding=0)
        self.relu   = nn.ReLU()
        self.pool   = nn.MaxPool2d(kernel_size=2, stride=2)
        self.flatten = nn.Flatten()
        self.fc     = nn.Linear(12 * 13 * 13, 10)

    def forward(self, x):
        x = self.conv(x)
        x = self.relu(x)
        x = self.pool(x)
        x = self.flatten(x)
        return self.fc(x)

device = torch.device('cuda' if torch.cuda.is_available() else 'cpu')
model = Net().to(device)

criterion = nn.CrossEntropyLoss()
optimizer = optim.Adam(model.parameters())

# --- Training ---
for epoch in range(1, 3):
    model.train()
    total, correct = 0, 0
    for data, target in train_loader:
        data, target = data.to(device), target.to(device)
        optimizer.zero_grad()
        output = model(data)
        loss = criterion(output, target)
        loss.backward()
        optimizer.step()
        preds = output.argmax(dim=1)
        total += target.size(0)
        correct += (preds == target).sum().item()
    acc = correct / total
    print(f"Epoch {epoch:2d} - Train accuracy: {acc:.4%}")

# --- Preview weights ---
print("\nFirst Conv2D layer weights (float):")
print(model.conv.weight.detach().cpu().numpy())

# --- Evaluate float model ---
model.eval()
correct, total = 0, 0
with torch.no_grad():
    for data, target in test_loader:
        data, target = data.to(device), target.to(device)
        output = model(data)
        preds = output.argmax(dim=1)
        total += target.size(0)
        correct += (preds == target).sum().item()
float_acc = correct / total
print(f"\nFloat32 model test accuracy: {float_acc:.4%}\n")

# --- 4) Static quantization setup ---
model.cpu()
model.eval()
# Fuse modules for quantization
model_fused = Net()
model_fused.load_state_dict(model.state_dict())
model_fused.eval()
# torch.quantization.fuse_modules(model_fused, [['conv', 'relu']], inplace=True)
# Specify quantization configuration
model_fused.qconfig = torch.quantization.get_default_qconfig('qnnpack')
torch.quantization.prepare(model_fused, inplace=True)

# Calibration with a subset of training data
print("Calibrating quantization with training data...")
with torch.no_grad():
    for idx, (data, _) in enumerate(train_loader):
        model_fused(data)
        if idx >= 100:  # use ~100 batches for calibration
            break

# Convert to int8
model_int8 = torch.quantization.convert(model_fused, inplace=True)

# --- Evaluate quantized model ---
correct, total = 0, 0
with torch.no_grad():
    for data, target in test_loader:
        output = model_int8(data)
        preds = output.argmax(dim=1)
        total += target.size(0)
        correct += (preds == target).sum().item()
quant_acc = correct / total
print(f"Quantized INT8 model accuracy: {quant_acc:.4%}\n")

# --- 5) Export quantized weights to Quartus .mif files ---
out_dir = pathlib.Path("quartus_weights_mif")
out_dir.mkdir(exist_ok=True)
state_dict = model_int8.state_dict()

for name, tensor in state_dict.items():
    # Export only weight and bias tensors
    if 'weight' in name or 'bias' in name:
        q = tensor.flatten().numpy().astype(np.int8)
        depth = q.size
        width = 8
        safe_name = name.replace('.', '_')
        mif_path = out_dir / f"{safe_name}.mif"
        with open(mif_path, 'w') as f:
            f.write(f"DEPTH = {depth};\n")
            f.write(f"WIDTH = {width};\n")
            f.write("ADDRESS_RADIX = HEX;\n")
            f.write("DATA_RADIX = HEX;\n")
            f.write("CONTENT BEGIN\n")
            for addr, val in enumerate(q):
                f.write(f"    {addr:04X} : {(val & 0xFF):02X};\n")
            f.write("END;\n")
        print(f"Written {mif_path}")