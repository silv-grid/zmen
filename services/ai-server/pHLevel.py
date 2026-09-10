import cv2
import numpy as np
from scipy import stats
from fastapi import FastAPI, File, UploadFile, HTTPException

class Litmus_Paper:
    def __init__(self, file_path: str):
        
        self.bands, self.ph_level = self.process_litmus_paper(file_path)
    

    def process_litmus_paper(self, image_path: str):
        img = cv2.imread(image_path)
        if img is None:
            raise HTTPException(status_code=400, detail="Invalid image file")
        
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        img_rgb = cv2.resize(img_rgb, (60, 200))
        img_hsv = cv2.cvtColor(img_rgb, cv2.COLOR_RGB2HSV)
        
        band_height = img_hsv.shape[0] // 4
        bands = np.zeros(4)

        for i in range(4):
            band_roi = img_hsv[i * band_height : (i + 1) * band_height, :]
            hue_channel = band_roi[:, :, 0].flatten()
            mode_hue = stats.mode(hue_channel, keepdims=True)[0][0]  # Fix for getting mode
            bands[i] = mode_hue
        
        ph_level = str(self.ph_identifier(*bands))
        return bands, ph_level

    def ph_identifier(self, band1, band2, band3, band4):
        unknownPH = "Unknown, Please refer to manual checking"
        if 168 < band1 < 175:
            return 0
        elif 145 < band1 < 152:
            return 1
        elif 5 < band1 < 8:
            return 2
        elif 8 < band1 < 12:
            return 3
        elif 12 < band1 < 15:
            return 4
        elif 15 < band1 < 18:
            return 5
        elif 18 < band1 < 22:
            if 95 < band3 < 98:
                if 18 < band2 < 22:
                    return 6
                elif 27 < band2 < 30:
                    return 7
                elif 44 < band2 < 47:
                    return 8
                else:
                    return unknownPH
            elif 99 < band3 < 103:
                return 9
            elif 110 < band3 < 115:
                return 10
            elif 128 < band3 < 132:
                return 11
            elif 138 < band3 < 142:
                if 11 < band4 < 14:
                    return 12
                elif 7 < band4 < 11:
                    return 13
                elif 3 < band4 < 6:
                    return 14
                else:
                    return unknownPH
            else:
                return unknownPH
        else:
            return unknownPH