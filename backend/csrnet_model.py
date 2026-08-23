"""
CSRNet model definition + a small helper to load weights and run inference.
Pulled out into its own module so main.py can import it cleanly.

CSRNet architecture recap:
- Frontend: first 10 conv layers of VGG16 (3 maxpools -> 1/8 resolution)
- Backend: 6 dilated conv layers (dilation=2) to grow the receptive field
  without further downsampling
- Output: 1-channel density map at 1/8 input resolution; sum it for a count
"""

from pathlib import Path
from typing import Optional, Tuple

import cv2
import numpy as np
import torch
import torch.nn as nn
from torchvision import transforms


def make_layers(cfg, in_channels=3, batch_norm=False, dilation=False):
    d_rate = 2 if dilation else 1
    layers = []
    for v in cfg:
        if v == "M":
            layers += [nn.MaxPool2d(kernel_size=2, stride=2)]
        else:
            conv2d = nn.Conv2d(in_channels, v, kernel_size=3, padding=d_rate, dilation=d_rate)
            layers += ([conv2d, nn.BatchNorm2d(v), nn.ReLU(inplace=True)] if batch_norm
                       else [conv2d, nn.ReLU(inplace=True)])
            in_channels = v
    return nn.Sequential(*layers)


class CSRNet(nn.Module):
    def __init__(self):
        super().__init__()
        frontend_feat = [64, 64, "M", 128, 128, "M", 256, 256, 256, "M", 512, 512, 512]
        backend_feat = [512, 512, 512, 256, 128, 64]
        self.frontend = make_layers(frontend_feat)
        self.backend = make_layers(backend_feat, in_channels=512, dilation=True)
        self.output_layer = nn.Conv2d(64, 1, kernel_size=1)

    def forward(self, x):
        x = self.frontend(x)
        x = self.backend(x)
        return self.output_layer(x)


_preprocess = transforms.Compose([
    transforms.ToTensor(),
    transforms.Normalize(mean=[0.485, 0.456, 0.406], std=[0.229, 0.224, 0.225]),
])


def load_csrnet(weights_path: Path) -> Tuple[Optional[CSRNet], Optional[torch.device]]:
    """Returns (model, device), or (None, None) if no weights file exists yet.

    Callers should treat (None, None) as "fall back to a density proxy" so
    the whole system still runs end-to-end before you've downloaded real
    CSRNet weights.
    """
    if not weights_path.exists():
        return None, None

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    model = CSRNet().to(device)
    checkpoint = torch.load(weights_path, map_location=device)
    state_dict = checkpoint.get("state_dict", checkpoint) if isinstance(checkpoint, dict) else checkpoint
    model.load_state_dict(state_dict)
    model.eval()
    return model, device


@torch.no_grad()
def csrnet_density(model: CSRNet, device: torch.device, frame_bgr: np.ndarray,
                    max_side: int = 640) -> float:
    """Runs CSRNet on a frame, downscaling first if it's larger than
    max_side on its longest edge.

    This matters a lot on CPU: CSRNet's VGG16 frontend run on a full
    1080p/4K frame can take tens of seconds per frame -- easily looking
    like the process has hung when it's actually just grinding through
    convolutions. Downscaling first cuts that dramatically. The density
    map sum stays a valid relative count either way (it's an estimate,
    not a literal per-pixel headcount), so this doesn't meaningfully hurt
    accuracy for the risk-scoring use case.
    """
    h, w = frame_bgr.shape[:2]
    longest = max(h, w)
    if longest > max_side:
        scale = max_side / longest
        frame_bgr = cv2.resize(frame_bgr, (int(w * scale), int(h * scale)))

    rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
    tensor = _preprocess(rgb).unsqueeze(0).to(device)
    density_map = model(tensor)
    return float(density_map.sum().item())
