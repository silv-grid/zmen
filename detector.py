import tensorflow as tf
import cv2
import numpy as np

class Detector:
    def __init__(self, input_image_path):
        model_path = r"sperm_detect_version1.tflite"
        interpreter = tf.lite.Interpreter(model_path)
        interpreter.allocate_tensors()
        print("Model loaded successfully.")

        input_details = interpreter.get_input_details()
        output_details = interpreter.get_output_details()

        input_shape = input_details[0]['shape']

        original_image, input_data = self.preprocess_image(input_image_path, input_shape)

        interpreter.set_tensor(input_details[0]['index'], input_data)
        interpreter.invoke()

        boxes = interpreter.get_tensor(output_details[0]['index'])
        classes = interpreter.get_tensor(output_details[1]['index'])
        self.num_detections = interpreter.get_tensor(output_details[2]['index'])
        scores = interpreter.get_tensor(output_details[3]['index'])

        self.num_detections = int(self.num_detections[0])
        self.sperm_concentration = round(((((self.num_detections*20)/(.2*.1))*1000)/1_000_000))
        scores = scores.squeeze()

        confidence_threshold = 0.3
        valid_detections = sum(score > confidence_threshold for score in scores[:self.num_detections])

        print(f"Total detected objects: {self.num_detections}")
        print(f"Number of detected objects above {confidence_threshold*100}% confidence: {valid_detections}")

    def preprocess_image(self, image_path, input_shape):
        image = cv2.imread(image_path)
        if image is None:
            raise ValueError(f"Failed to load image: {image_path}")
        image_rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
        resized_image = cv2.resize(image_rgb, (input_shape[1], input_shape[2]))
        input_data = np.expand_dims(resized_image, axis=0).astype(np.uint8)
        return image, input_data

if __name__ == "__main__":
    image_path = r"uploads/sample1.jpg"
    test = Detector(image_path)