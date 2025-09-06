provider "aws" {
  region = "us-west-2" # Change the region as needed
}

resource "aws_s3_bucket" "covid19_data" {
  bucket = "projectpro-covid19-test-data1-bhavya1"
}

resource "aws_s3_object" "folders" {
  for_each = toset([
    "covid19/",
    "covid19/archival/",
    "covid19/archival/confirmed/",
    "covid19/archival/deaths/",
    "covid19/archival/recovered/",
    "covid19/bin/",
    "covid19/confirmed/",
    "covid19/deaths/",
    "covid19/processedData/",
    "covid19/recovered/"
  ])
  
  bucket       = aws_s3_bucket.covid19_data.id
  key          = each.value
  content_type = "application/x-directory"
}
