# Rebuild the system fontconfig cache from scratch so fonts installed during
# image or ISO setup are always indexed.
fc-cache -rs
